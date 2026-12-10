import 'dart:isolate';

/// 主线程 -> 离线 ASR Worker Isolate 的指令集
sealed class AsrIsolateCommand {
  const AsrIsolateCommand();
}

class AsrLoadModelCmd extends AsrIsolateCommand {
  const AsrLoadModelCmd({
    required this.requestId,
    required this.modelDirPath,
    this.numThreads = 4,
  });

  final int requestId;
  final String modelDirPath;
  final int numThreads;
}

class AsrStartStreamCmd extends AsrIsolateCommand {
  const AsrStartStreamCmd({required this.sessionId});
  final int sessionId;
}

class AsrFeedPcmCmd extends AsrIsolateCommand {
  const AsrFeedPcmCmd({
    required this.sessionId,
    required this.pcm16LeData,
  });

  final int sessionId;
  final TransferableTypedData pcm16LeData;
}

class AsrStopStreamCmd extends AsrIsolateCommand {
  const AsrStopStreamCmd({
    required this.requestId,
    required this.sessionId,
  });

  final int requestId;
  final int sessionId;
}

class AsrTranscribeWavCmd extends AsrIsolateCommand {
  const AsrTranscribeWavCmd({
    required this.requestId,
    required this.wavFilePath,
  });

  final int requestId;
  final String wavFilePath;
}

class AsrDisposeCmd extends AsrIsolateCommand {
  const AsrDisposeCmd({required this.requestId});
  final int requestId;
}

/// 离线 ASR Worker Isolate -> 主线程的事件集
sealed class AsrIsolateEvent {
  const AsrIsolateEvent();
}

class AsrAckEvent extends AsrIsolateEvent {
  const AsrAckEvent({required this.requestId});
  final int requestId;
}

class AsrErrorEvent extends AsrIsolateEvent {
  const AsrErrorEvent({
    required this.requestId,
    required this.message,
  });

  final int requestId;
  final String message;
}

class AsrLiveSegmentEvent extends AsrIsolateEvent {
  const AsrLiveSegmentEvent({
    required this.sessionId,
    required this.startSec,
    required this.text,
  });

  final int sessionId;
  final double startSec;
  final String text;
}

class AsrFileSegmentsEvent extends AsrIsolateEvent {
  const AsrFileSegmentsEvent({
    required this.requestId,
    required this.segments,
  });

  final int requestId;
  final List<Map<String, Object?>> segments;
}
