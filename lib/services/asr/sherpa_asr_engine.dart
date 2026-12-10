import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/model_downloader.dart';
import '../../models/transcript_segment.dart';
import '../audio/native_audio_decoder.dart';
import 'asr_engine.dart';
import 'asr_isolate_messages.dart';
import 'asr_isolate_worker.dart';

/// 基于独立 Dart Isolate + sherpa_onnx + Silero VAD 的生产级 100% 离线语音引擎
class SherpaAsrEngine extends AsrEngine {
  SherpaAsrEngine({
    required ModelDownloader downloader,
    NativeAudioDecoder decoder = const NativeAudioDecoder(),
  })  : _downloader = downloader,
        _decoder = decoder;

  final ModelDownloader _downloader;
  final NativeAudioDecoder _decoder;

  Isolate? _isolate;
  ReceivePort? _receivePort;
  SendPort? _workerSendPort;
  bool _modelLoaded = false;

  int _nextRequestId = 1;
  int _nextSessionId = 1;
  final Map<int, Completer<Object?>> _pendingRequests =
      <int, Completer<Object?>>{};
  final Map<int, StreamController<TranscriptSegment>> _liveControllers =
      <int, StreamController<TranscriptSegment>>{};
  final Map<int, int> _liveOrderCounters = <int, int>{};
  final Map<int, String> _liveMemoIds = <int, String>{};

  @override
  Future<bool> isModelReady() => _downloader.isModelReadyQuick();

  Future<void> _ensureIsolateSpawned() async {
    if (_isolate != null && _workerSendPort != null) {
      return;
    }

    final ReceivePort mainPort = ReceivePort();
    _receivePort = mainPort;
    final Completer<SendPort> handshake = Completer<SendPort>();

    mainPort.listen((Object? message) {
      if (message is SendPort && !handshake.isCompleted) {
        handshake.complete(message);
        return;
      }
      if (message is AsrIsolateEvent) {
        _onWorkerEvent(message);
      }
    });

    _isolate = await Isolate.spawn<SendPort>(
      asrIsolateEntryPoint,
      mainPort.sendPort,
      debugName: 'VoxTraceAsrIsolate',
    );
    _workerSendPort = await handshake.future;
  }

  void _onWorkerEvent(AsrIsolateEvent event) {
    switch (event) {
      case AsrAckEvent():
        _pendingRequests.remove(event.requestId)?.complete(null);
      case AsrErrorEvent():
        _pendingRequests
            .remove(event.requestId)
            ?.completeError(StateError(event.message));
      case AsrLiveSegmentEvent():
        final StreamController<TranscriptSegment>? ctrl =
            _liveControllers[event.sessionId];
        if (ctrl != null && !ctrl.isClosed) {
          final int order = _liveOrderCounters[event.sessionId] ?? 0;
          _liveOrderCounters[event.sessionId] = order + 1;
          ctrl.add(
            TranscriptSegment(
              memoId: _liveMemoIds[event.sessionId] ?? '',
              startSec: event.startSec,
              text: event.text,
              sortOrder: order,
            ),
          );
        }
      case AsrFileSegmentsEvent():
        _pendingRequests.remove(event.requestId)?.complete(event.segments);
    }
  }

  @override
  Future<void> loadModel(String modelDirPath) async {
    await _ensureIsolateSpawned();
    final int reqId = _nextRequestId++;
    final Completer<Object?> completer = Completer<Object?>();
    _pendingRequests[reqId] = completer;

    _workerSendPort!.send(
      AsrLoadModelCmd(
        requestId: reqId,
        modelDirPath: modelDirPath,
        numThreads: 4,
      ),
    );
    await completer.future;
    _modelLoaded = true;
  }

  Future<void> _ensureModelLoaded() async {
    if (_modelLoaded && _workerSendPort != null) {
      return;
    }
    final Directory dir = await _downloader.resolveModelDir();
    await loadModel(dir.path);
  }

  @override
  Stream<String> transcribeStream(Stream<List<int>> pcm16kStream) {
    return transcribeSegmentStream(pcm16kStream, memoId: '')
        .map((TranscriptSegment seg) => seg.text);
  }

  @override
  Stream<TranscriptSegment> transcribeSegmentStream(
    Stream<List<int>> pcm16kStream, {
    required String memoId,
  }) {
    final int sessionId = _nextSessionId++;
    final StreamController<TranscriptSegment> controller =
        StreamController<TranscriptSegment>();

    _liveControllers[sessionId] = controller;
    _liveOrderCounters[sessionId] = 0;
    _liveMemoIds[sessionId] = memoId;

    StreamSubscription<List<int>>? pcmSub;

    Future<void>(() async {
      try {
        await _ensureModelLoaded();
        _workerSendPort!.send(AsrStartStreamCmd(sessionId: sessionId));

        pcmSub = pcm16kStream.listen(
          (List<int> chunk) {
            if (chunk.isEmpty || _workerSendPort == null) {
              return;
            }
            final Uint8List typed =
                chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
            final TransferableTypedData transferable =
                TransferableTypedData.fromList(<TypedData>[typed]);
            _workerSendPort!.send(
              AsrFeedPcmCmd(
                sessionId: sessionId,
                pcm16LeData: transferable,
              ),
            );
          },
          onDone: () async {
            await _flushAndCloseLiveSession(sessionId, controller);
          },
          onError: (Object err, StackTrace st) async {
            if (!controller.isClosed) {
              controller.addError(err, st);
            }
            await _flushAndCloseLiveSession(sessionId, controller);
          },
        );
      } catch (e, st) {
        if (!controller.isClosed) {
          controller.addError(e, st);
        }
        _cleanupLiveSessionMaps(sessionId);
        await controller.close();
      }
    });

    controller.onCancel = () async {
      await pcmSub?.cancel();
      await _flushAndCloseLiveSession(sessionId, controller);
    };

    return controller.stream;
  }

  Future<void> _flushAndCloseLiveSession(
    int sessionId,
    StreamController<TranscriptSegment> controller,
  ) async {
    if (!_liveControllers.containsKey(sessionId)) {
      return;
    }
    if (_workerSendPort != null) {
      final int reqId = _nextRequestId++;
      final Completer<Object?> completer = Completer<Object?>();
      _pendingRequests[reqId] = completer;
      _workerSendPort!.send(
        AsrStopStreamCmd(requestId: reqId, sessionId: sessionId),
      );
      try {
        await completer.future.timeout(const Duration(seconds: 6));
      } catch (_) {}
    }
    _cleanupLiveSessionMaps(sessionId);
    if (!controller.isClosed) {
      await controller.close();
    }
  }

  void _cleanupLiveSessionMaps(int sessionId) {
    _liveControllers.remove(sessionId);
    _liveOrderCounters.remove(sessionId);
    _liveMemoIds.remove(sessionId);
  }

  @override
  Future<List<TranscriptSegment>> transcribeFile(String audioFilePath) async {
    await _ensureModelLoaded();
    final Directory tmpDir = await getTemporaryDirectory();
    final String tempWav = p.join(
      tmpDir.path,
      'decode_${DateTime.now().microsecondsSinceEpoch}.wav',
    );

    DecodedWavResult? decoded;
    try {
      decoded = await _decoder.decodeTo16kMonoWav(
        inputPath: audioFilePath,
        tempOutputWavPath: tempWav,
      );

      final int reqId = _nextRequestId++;
      final Completer<Object?> completer = Completer<Object?>();
      _pendingRequests[reqId] = completer;

      _workerSendPort!.send(
        AsrTranscribeWavCmd(
          requestId: reqId,
          wavFilePath: decoded.wavPath,
        ),
      );

      final List<Map<String, Object?>> rawList =
          (await completer.future as List<Map<String, Object?>>?) ??
              const <Map<String, Object?>>[];

      return List<TranscriptSegment>.generate(rawList.length, (int idx) {
        final Map<String, Object?> item = rawList[idx];
        return TranscriptSegment(
          memoId: '',
          startSec: ((item['start_sec'] as num?)?.toDouble() ?? 0.0),
          text: (item['text'] as String?) ?? '',
          sortOrder: idx,
        );
      });
    } finally {
      if (decoded != null && decoded.isTemporaryFile) {
        final File tempFile = File(decoded.wavPath);
        if (tempFile.existsSync()) {
          try {
            await tempFile.delete();
          } catch (_) {}
        }
      }
    }
  }

  @override
  Future<void> dispose() async {
    if (_workerSendPort != null) {
      final int reqId = _nextRequestId++;
      final Completer<Object?> completer = Completer<Object?>();
      _pendingRequests[reqId] = completer;
      _workerSendPort!.send(AsrDisposeCmd(requestId: reqId));
      try {
        await completer.future.timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _workerSendPort = null;
    _receivePort?.close();
    _receivePort = null;
    _modelLoaded = false;
    _pendingRequests.clear();
  }
}
