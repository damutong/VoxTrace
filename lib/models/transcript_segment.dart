/// 转写段落模型（严格对应 SQLite `transcript_segments` 表）
class TranscriptSegment {
  const TranscriptSegment({
    this.id,
    required this.memoId,
    required this.startSec,
    required this.text,
    required this.sortOrder,
  });

  final int? id;
  final String memoId;
  final double startSec;
  final String text;
  final int sortOrder;

  TranscriptSegment copyWith({
    int? id,
    String? memoId,
    double? startSec,
    String? text,
    int? sortOrder,
  }) {
    return TranscriptSegment(
      id: id ?? this.id,
      memoId: memoId ?? this.memoId,
      startSec: startSec ?? this.startSec,
      text: text ?? this.text,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'memo_id': memoId,
      'start_sec': startSec,
      'text': text,
      'sort_order': sortOrder,
    };
  }

  factory TranscriptSegment.fromMap(Map<String, Object?> map) {
    return TranscriptSegment(
      id: map['id'] as int?,
      memoId: map['memo_id'] as String,
      startSec: (map['start_sec'] as num).toDouble(),
      text: map['text'] as String,
      sortOrder: (map['sort_order'] as num).toInt(),
    );
  }
}
