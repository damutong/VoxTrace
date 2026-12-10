import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'amplitude_meter.dart';
import 'wav_file_writer.dart';

/// 麦克风 16kHz 单声道 PCM 三路分流录制器：
/// 1) 实时写入标准 44B RIFF WAV 文件供回放与断电恢复
/// 2) 每 ~130ms 输出 30 根动态声波高度数组驱动 UI
/// 3) 广播原始 PCM 字节流供离线 ASR Isolate 实时识别
class PcmWavTeeRecorder {
  PcmWavTeeRecorder({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  final AmplitudeMeter _meter = AmplitudeMeter();

  WavFileWriter? _wavWriter;
  StreamSubscription<Uint8List>? _micSub;
  StreamController<List<int>>? _asrPcmController;
  StreamController<List<double>>? _waveformController;

  DateTime? _lastWaveEmit;
  DateTime? _lastHeaderFlush;
  bool _isRecording = false;
  bool _isPaused = false;

  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;

  Stream<List<int>>? get pcmStream => _asrPcmController?.stream;
  Stream<List<double>>? get waveformStream => _waveformController?.stream;

  Future<bool> hasPermission() => _recorder.hasPermission();

  Future<void> start({required String outputWavPath}) async {
    if (_isRecording) {
      await stop();
    }

    _meter.reset();
    _wavWriter = WavFileWriter(filePath: outputWavPath);
    await _wavWriter!.open();

    _asrPcmController = StreamController<List<int>>.broadcast();
    _waveformController = StreamController<List<double>>.broadcast();

    final Stream<Uint8List> rawStream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        autoGain: true,
        noiseSuppress: true,
        echoCancel: false,
      ),
    );

    _isRecording = true;
    _isPaused = false;
    _lastWaveEmit = DateTime.fromMillisecondsSinceEpoch(0);
    _lastHeaderFlush = DateTime.now();

    _micSub = rawStream.listen(
      (Uint8List chunk) {
        if (!_isRecording || _isPaused || chunk.isEmpty) {
          return;
        }
        // 支路 1：异步追加写入 WAV 文件并每 5 秒刷新一次 RIFF 头防断电丢数据
        _wavWriter?.writePcmChunk(chunk);
        final DateTime now = DateTime.now();
        if (_lastHeaderFlush == null ||
            now.difference(_lastHeaderFlush!).inSeconds >= 5) {
          _lastHeaderFlush = now;
          _wavWriter?.flushHeader();
        }

        // 支路 2：节流 ~130ms 计算 30 根声波高度
        if (_lastWaveEmit == null ||
            now.difference(_lastWaveEmit!).inMilliseconds >= 130) {
          _lastWaveEmit = now;
          final List<double> bars = _meter.nextBarHeights(chunk);
          if (!(_waveformController?.isClosed ?? true)) {
            _waveformController?.add(bars);
          }
        }

        // 支路 3：推送至离线 ASR 识别流
        if (!(_asrPcmController?.isClosed ?? true)) {
          _asrPcmController?.add(chunk);
        }
      },
      onError: (Object err, StackTrace st) {
        if (!(_asrPcmController?.isClosed ?? true)) {
          _asrPcmController?.addError(err, st);
        }
      },
    );
  }

  Future<void> pause() async {
    if (!_isRecording || _isPaused) {
      return;
    }
    _isPaused = true;
    await _recorder.pause();
    await _wavWriter?.flushHeader();
    if (!(_waveformController?.isClosed ?? true)) {
      _waveformController?.add(AmplitudeMeter.pausedBars());
    }
  }

  Future<void> resume() async {
    if (!_isRecording || !_isPaused) {
      return;
    }
    await _recorder.resume();
    _isPaused = false;
  }

  /// 停止采集并封口 WAV 头，返回音频总秒数
  Future<int> stop() async {
    if (!_isRecording) {
      return 0;
    }
    _isRecording = false;
    _isPaused = false;

    await _micSub?.cancel();
    _micSub = null;

    try {
      await _recorder.stop();
    } catch (_) {
      // 忽略底层录音器已停止异常
    }

    final int durationSec = await (_wavWriter?.close() ?? Future<int>.value(0));
    _wavWriter = null;

    await _asrPcmController?.close();
    _asrPcmController = null;

    await _waveformController?.close();
    _waveformController = null;

    return durationSec;
  }

  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
  }
}
