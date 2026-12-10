import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

import 'asr_isolate_messages.dart';

/// 独立离线 ASR 推理 Isolate 入口：严禁在 UI 主线程运行任何 ONNX 推理
void asrIsolateEntryPoint(SendPort mainSendPort) {
  final ReceivePort workerReceivePort = ReceivePort();
  mainSendPort.send(workerReceivePort.sendPort);

  final _AsrWorkerRuntime runtime = _AsrWorkerRuntime(mainSendPort);
  workerReceivePort.listen((Object? rawMessage) {
    if (rawMessage is AsrIsolateCommand) {
      runtime.handleCommand(rawMessage, workerReceivePort);
    }
  });
}

class _AsrWorkerRuntime {
  _AsrWorkerRuntime(this._mainSendPort);

  final SendPort _mainSendPort;
  static final RegExp _specialTagRegex = RegExp(r'<\|[^|>]+\|>');
  static const int _sampleRate = 16000;
  static const int _vadWindowSize = 512;

  bool _bindingsInitialized = false;
  String? _loadedModelDir;
  sherpa_onnx.OfflineRecognizer? _recognizer;
  sherpa_onnx.VoiceActivityDetector? _liveVad;

  int _activeSessionId = 0;
  final List<double> _residualSamples = <double>[];

  void handleCommand(AsrIsolateCommand cmd, ReceivePort selfPort) {
    switch (cmd) {
      case AsrLoadModelCmd():
        _handleLoadModel(cmd);
      case AsrStartStreamCmd():
        _handleStartStream(cmd);
      case AsrFeedPcmCmd():
        _handleFeedPcm(cmd);
      case AsrStopStreamCmd():
        _handleStopStream(cmd);
      case AsrTranscribeWavCmd():
        _handleTranscribeWav(cmd);
      case AsrDisposeCmd():
        _releaseNativeResources();
        _mainSendPort.send(AsrAckEvent(requestId: cmd.requestId));
        selfPort.close();
    }
  }

  void _ensureBindings() {
    if (!_bindingsInitialized) {
      sherpa_onnx.initBindings();
      _bindingsInitialized = true;
    }
  }

  sherpa_onnx.VadModelConfig _buildVadConfig(String modelDir) {
    return sherpa_onnx.VadModelConfig(
      sileroVad: sherpa_onnx.SileroVadModelConfig(
        model: p.join(modelDir, 'silero_vad.onnx'),
        threshold: 0.45,
        minSilenceDuration: 0.45,
        minSpeechDuration: 0.22,
        windowSize: _vadWindowSize,
        maxSpeechDuration: 12.0,
      ),
      sampleRate: _sampleRate,
      numThreads: 1,
      provider: 'cpu',
      debug: false,
    );
  }

  void _handleLoadModel(AsrLoadModelCmd cmd) {
    try {
      _ensureBindings();
      if (_recognizer != null && _loadedModelDir == cmd.modelDirPath) {
        _mainSendPort.send(AsrAckEvent(requestId: cmd.requestId));
        return;
      }

      _releaseNativeResources();

      final String modelPath = p.join(cmd.modelDirPath, 'model.int8.onnx');
      final String tokensPath = p.join(cmd.modelDirPath, 'tokens.txt');

      final sherpa_onnx.OfflineRecognizerConfig recConfig =
          sherpa_onnx.OfflineRecognizerConfig(
        model: sherpa_onnx.OfflineModelConfig(
          senseVoice: sherpa_onnx.OfflineSenseVoiceModelConfig(
            model: modelPath,
            language: '',
            useInverseTextNormalization: true,
          ),
          tokens: tokensPath,
          numThreads: cmd.numThreads.clamp(1, 8),
          provider: 'cpu',
          debug: false,
        ),
      );

      _recognizer = sherpa_onnx.OfflineRecognizer(recConfig);
      _liveVad = sherpa_onnx.VoiceActivityDetector(
        config: _buildVadConfig(cmd.modelDirPath),
        bufferSizeInSeconds: 60.0,
      );
      _loadedModelDir = cmd.modelDirPath;

      _mainSendPort.send(AsrAckEvent(requestId: cmd.requestId));
    } catch (e) {
      _mainSendPort.send(
        AsrErrorEvent(
          requestId: cmd.requestId,
          message: '离线语音引擎初始化失败: $e',
        ),
      );
    }
  }

  void _handleStartStream(AsrStartStreamCmd cmd) {
    _activeSessionId = cmd.sessionId;
    _residualSamples.clear();
    _liveVad?.reset();
  }

  void _handleFeedPcm(AsrFeedPcmCmd cmd) {
    if (cmd.sessionId != _activeSessionId ||
        _liveVad == null ||
        _recognizer == null) {
      return;
    }

    final ByteBuffer rawBuffer = cmd.pcm16LeData.materialize();
    final Uint8List bytes = rawBuffer.asUint8List();
    final int sampleCount = bytes.length ~/ 2;
    if (sampleCount <= 0) {
      return;
    }

    final ByteData bd = ByteData.sublistView(bytes);
    for (int i = 0; i < sampleCount; i++) {
      _residualSamples.add(bd.getInt16(i * 2, Endian.little) / 32768.0);
    }

    while (_residualSamples.length >= _vadWindowSize) {
      final Float32List window = Float32List(_vadWindowSize);
      for (int i = 0; i < _vadWindowSize; i++) {
        window[i] = _residualSamples[i];
      }
      _residualSamples.removeRange(0, _vadWindowSize);
      _liveVad!.acceptWaveform(window);
      _drainLiveVadSegments(cmd.sessionId);
    }
  }

  void _handleStopStream(AsrStopStreamCmd cmd) {
    try {
      if (cmd.sessionId == _activeSessionId &&
          _liveVad != null &&
          _recognizer != null) {
        if (_residualSamples.isNotEmpty) {
          final Float32List padded = Float32List(_vadWindowSize);
          for (int i = 0; i < _residualSamples.length; i++) {
            padded[i] = _residualSamples[i];
          }
          _residualSamples.clear();
          _liveVad!.acceptWaveform(padded);
        }
        _liveVad!.flush();
        _drainLiveVadSegments(cmd.sessionId);
        _liveVad!.reset();
      }
      _mainSendPort.send(AsrAckEvent(requestId: cmd.requestId));
    } catch (e) {
      _mainSendPort.send(
        AsrErrorEvent(
          requestId: cmd.requestId,
          message: '结束实时语音流异常: $e',
        ),
      );
    }
  }

  void _drainLiveVadSegments(int sessionId) {
    final sherpa_onnx.VoiceActivityDetector? vad = _liveVad;
    if (vad == null) {
      return;
    }
    while (!vad.isEmpty()) {
      final sherpa_onnx.SpeechSegment seg = vad.front();
      vad.pop();
      final String text = _decodeSamples(seg.samples);
      if (text.isNotEmpty) {
        final double startSec = (seg.start / _sampleRate).clamp(0.0, 86400.0);
        _mainSendPort.send(
          AsrLiveSegmentEvent(
            sessionId: sessionId,
            startSec: startSec,
            text: text,
          ),
        );
      }
    }
  }

  void _handleTranscribeWav(AsrTranscribeWavCmd cmd) {
    if (_recognizer == null || _loadedModelDir == null) {
      _mainSendPort.send(
        AsrErrorEvent(
          requestId: cmd.requestId,
          message: '离线模型尚未加载就绪',
        ),
      );
      return;
    }

    sherpa_onnx.VoiceActivityDetector? batchVad;
    try {
      final sherpa_onnx.WaveData wave = sherpa_onnx.readWave(cmd.wavFilePath);
      if (wave.samples.isEmpty) {
        _mainSendPort.send(
          AsrFileSegmentsEvent(
            requestId: cmd.requestId,
            segments: const <Map<String, Object?>>[],
          ),
        );
        return;
      }

      batchVad = sherpa_onnx.VoiceActivityDetector(
        config: _buildVadConfig(_loadedModelDir!),
        bufferSizeInSeconds: 120.0,
      );

      final List<Map<String, Object?>> outSegments = <Map<String, Object?>>[];
      final Float32List allSamples = wave.samples;
      int offset = 0;

      while (offset < allSamples.length) {
        final int end = (offset + _vadWindowSize <= allSamples.length)
            ? offset + _vadWindowSize
            : allSamples.length;
        final Float32List chunk = Float32List(_vadWindowSize);
        for (int i = offset; i < end; i++) {
          chunk[i - offset] = allSamples[i];
        }
        batchVad.acceptWaveform(chunk);
        offset = end;

        while (!batchVad.isEmpty()) {
          final sherpa_onnx.SpeechSegment seg = batchVad.front();
          batchVad.pop();
          final String text = _decodeSamples(seg.samples);
          if (text.isNotEmpty) {
            outSegments.add(<String, Object?>{
              'start_sec': (seg.start / _sampleRate).clamp(0.0, 86400.0),
              'text': text,
            });
          }
        }
      }

      batchVad.flush();
      while (!batchVad.isEmpty()) {
        final sherpa_onnx.SpeechSegment seg = batchVad.front();
        batchVad.pop();
        final String text = _decodeSamples(seg.samples);
        if (text.isNotEmpty) {
          outSegments.add(<String, Object?>{
            'start_sec': (seg.start / _sampleRate).clamp(0.0, 86400.0),
            'text': text,
          });
        }
      }

      // 极短片段（未被 VAD 切分）直接整段兜底解码一次
      if (outSegments.isEmpty && allSamples.length <= _sampleRate * 25) {
        final String fallbackText = _decodeSamples(allSamples);
        if (fallbackText.isNotEmpty) {
          outSegments.add(<String, Object?>{
            'start_sec': 0.0,
            'text': fallbackText,
          });
        }
      }

      _mainSendPort.send(
        AsrFileSegmentsEvent(
          requestId: cmd.requestId,
          segments: outSegments,
        ),
      );
    } catch (e) {
      _mainSendPort.send(
        AsrErrorEvent(
          requestId: cmd.requestId,
          message: '离线音频文件转写失败: $e',
        ),
      );
    } finally {
      batchVad?.free();
    }
  }

  String _decodeSamples(Float32List samples) {
    final sherpa_onnx.OfflineRecognizer? rec = _recognizer;
    if (rec == null || samples.isEmpty) {
      return '';
    }
    final sherpa_onnx.OfflineStream stream = rec.createStream();
    try {
      stream.acceptWaveform(samples: samples, sampleRate: _sampleRate);
      rec.decode(stream);
      final String raw = rec.getResult(stream).text;
      return raw.replaceAll(_specialTagRegex, '').trim();
    } finally {
      stream.free();
    }
  }

  void _releaseNativeResources() {
    _liveVad?.free();
    _liveVad = null;
    _recognizer?.free();
    _recognizer = null;
    _loadedModelDir = null;
  }
}
