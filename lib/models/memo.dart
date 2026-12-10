import 'transcript_segment.dart';

enum MemoSourceType {
  record('record'),
  importAudio('import');

  const MemoSourceType(this.dbValue);
  final String dbValue;

  static MemoSourceType fromDb(String raw) {
    return raw == 'import' ? MemoSourceType.importAudio : MemoSourceType.record;
  }
}

enum MemoStatus {
  done('done'),
  transcribing('transcribing'),
  failed('failed');

  const MemoStatus(this.dbValue);
  final String dbValue;

  static MemoStatus fromDb(String raw) {
    return switch (raw) {
      'transcribing' => MemoStatus.transcribing,
      'failed' => MemoStatus.failed,
      _ => MemoStatus.done,
    };
  }
}

/// 录音与转写记录主实体（严格对应 SQLite `memos` 表）
class Memo {
  const Memo({
    required this.id,
    required this.title,
    required this.createdAtMs,
    required this.durationSec,
    required this.audioPath,
    required this.sourceType,
    required this.status,
    this.segments = const <TranscriptSegment>[],
    this.segmentCountOverride,
    this.previewTextOverride,
  });

  final String id;
  final String title;
  final int createdAtMs;
  final int durationSec;
  final String audioPath;
  final MemoSourceType sourceType;
  final MemoStatus status;
  final List<TranscriptSegment> segments;
  final int? segmentCountOverride;
  final String? previewTextOverride;

  int get segmentCount => segmentCountOverride ?? segments.length;

  String get previewText {
    if (previewTextOverride != null && previewTextOverride!.isNotEmpty) {
      return previewTextOverride!;
    }
    if (segments.isEmpty) {
      return switch (status) {
        MemoStatus.transcribing => '正在本机离线转写语音内容…',
        MemoStatus.failed => '离线转写未完成，点击查看详情或重试',
        MemoStatus.done => '暂无识别到的有效语音文本',
      };
    }
    return segments.map((TranscriptSegment s) => s.text).join(' ');
  }

  Memo copyWith({
    String? id,
    String? title,
    int? createdAtMs,
    int? durationSec,
    String? audioPath,
    MemoSourceType? sourceType,
    MemoStatus? status,
    List<TranscriptSegment>? segments,
    int? segmentCountOverride,
    String? previewTextOverride,
  }) {
    return Memo(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      durationSec: durationSec ?? this.durationSec,
      audioPath: audioPath ?? this.audioPath,
      sourceType: sourceType ?? this.sourceType,
      status: status ?? this.status,
      segments: segments ?? this.segments,
      segmentCountOverride: segmentCountOverride ?? this.segmentCountOverride,
      previewTextOverride: previewTextOverride ?? this.previewTextOverride,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'created_at': createdAtMs,
      'duration_sec': durationSec,
      'audio_path': audioPath,
      'source_type': sourceType.dbValue,
      'status': status.dbValue,
    };
  }

  factory Memo.fromMap(
    Map<String, Object?> map, {
    List<TranscriptSegment> segments = const <TranscriptSegment>[],
  }) {
    return Memo(
      id: map['id'] as String,
      title: map['title'] as String,
      createdAtMs: (map['created_at'] as num).toInt(),
      durationSec: (map['duration_sec'] as num).toInt(),
      audioPath: map['audio_path'] as String,
      sourceType: MemoSourceType.fromDb(map['source_type'] as String),
      status: MemoStatus.fromDb(map['status'] as String),
      segments: segments,
      segmentCountOverride: (map['segment_count'] as num?)?.toInt(),
      previewTextOverride: map['preview_text'] as String?,
    );
  }
}
