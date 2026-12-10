import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../models/memo.dart';
import '../models/transcript_segment.dart';
import '../services/asr/mock_asr_engine.dart';
import '../services/audio/wav_file_writer.dart';
import 'database_helper.dart';

/// 本地录音与转写段落数据仓库
class MemoRepository {
  MemoRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;
  static const String _seedMetaKey = 'demo_seeded_v1';

  /// 首次启动若为空库，写入 3 条与原型一致的离线示例记录（删除后不再重复写入）
  Future<void> seedDemoMemosIfFirstRun() async {
    final Database db = await _dbHelper.database;
    final List<Map<String, Object?>> flag = await db.query(
      'app_meta',
      where: 'key = ?',
      whereArgs: <Object?>[_seedMetaKey],
      limit: 1,
    );
    if (flag.isNotEmpty) {
      return;
    }

    final int existingCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM memos'),
        ) ??
        0;
    await db.transaction((Transaction txn) async {
      if (existingCount == 0) {
        for (final Memo demo in MockAsrEngine.buildDemoMemos()) {
          await txn.insert('memos', demo.toMap());
          for (final TranscriptSegment seg in demo.segments) {
            await txn.insert('transcript_segments', seg.toMap());
          }
        }
      }
      await txn.insert(
        'app_meta',
        <String, Object?>{'key': _seedMetaKey, 'value': '1'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// 冷启动自愈：扫描异常中断遗留的 `status = 'transcribing'` 记录并修复 WAV 头
  Future<int> recoverInterruptedMemos() async {
    final Database db = await _dbHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'memos',
      where: 'status = ?',
      whereArgs: <Object?>[MemoStatus.transcribing.dbValue],
    );
    int recovered = 0;
    for (final Map<String, Object?> row in rows) {
      final String id = row['id'] as String;
      final String audioPath = row['audio_path'] as String;
      final File audioFile = File(audioPath);

      if (audioPath.isEmpty || !audioFile.existsSync() || audioFile.lengthSync() <= 44) {
        await db.delete('memos', where: 'id = ?', whereArgs: <Object?>[id]);
        continue;
      }

      int durationSec = (row['duration_sec'] as num).toInt();
      if (audioPath.toLowerCase().endsWith('.wav')) {
        final int repairedDuration = await WavFileWriter.repairHeaderIfNeeded(audioFile);
        if (repairedDuration > 0) {
          durationSec = repairedDuration;
        }
      }

      await db.update(
        'memos',
        <String, Object?>{
          'duration_sec': durationSec > 0 ? durationSec : 1,
          'status': MemoStatus.done.dbValue,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      recovered++;
    }
    return recovered;
  }

  /// 获取首页按创建时间倒序排列的全部记录（携带聚合段落数与摘要预览）
  Future<List<Memo>> listMemos() async {
    final Database db = await _dbHelper.database;
    final List<Map<String, Object?>> memoRows = await db.rawQuery('''
      SELECT
        m.*,
        (SELECT COUNT(*) FROM transcript_segments s WHERE s.memo_id = m.id) AS segment_count
      FROM memos m
      ORDER BY m.created_at DESC
    ''');

    if (memoRows.isEmpty) {
      return const <Memo>[];
    }

    final List<Memo> result = <Memo>[];
    for (final Map<String, Object?> row in memoRows) {
      final String memoId = row['id'] as String;
      final List<Map<String, Object?>> previewSegs = await db.query(
        'transcript_segments',
        columns: <String>['text'],
        where: 'memo_id = ?',
        whereArgs: <Object?>[memoId],
        orderBy: 'sort_order ASC',
        limit: 3,
      );
      final String preview = previewSegs
          .map((Map<String, Object?> r) => (r['text'] as String).trim())
          .where((String s) => s.isNotEmpty)
          .join(' ');
      result.add(
        Memo.fromMap(row).copyWith(
          previewTextOverride: preview.isEmpty ? null : preview,
        ),
      );
    }
    return result;
  }

  /// 获取单条完整记录及所有排序段落
  Future<Memo?> getMemoWithSegments(String memoId) async {
    final Database db = await _dbHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'memos',
      where: 'id = ?',
      whereArgs: <Object?>[memoId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final List<Map<String, Object?>> segRows = await db.query(
      'transcript_segments',
      where: 'memo_id = ?',
      whereArgs: <Object?>[memoId],
      orderBy: 'sort_order ASC, id ASC',
    );
    final List<TranscriptSegment> segments = segRows
        .map((Map<String, Object?> r) => TranscriptSegment.fromMap(r))
        .toList(growable: false);
    return Memo.fromMap(rows.first, segments: segments);
  }

  /// 新建或整单覆盖保存 Memo 与段落（事务原子操作）
  Future<void> saveMemoWithSegments(Memo memo) async {
    final Database db = await _dbHelper.database;
    await db.transaction((Transaction txn) async {
      await txn.insert(
        'memos',
        memo.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'transcript_segments',
        where: 'memo_id = ?',
        whereArgs: <Object?>[memo.id],
      );
      for (int i = 0; i < memo.segments.length; i++) {
        final TranscriptSegment seg = memo.segments[i].copyWith(
          memoId: memo.id,
          sortOrder: i,
        );
        await txn.insert('transcript_segments', seg.toMap());
      }
    });
  }

  /// 录音开始时预创建进行中记录
  Future<void> createPendingMemo(Memo memo) async {
    final Database db = await _dbHelper.database;
    await db.insert(
      'memos',
      memo.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 录音进行中增量落盘单条实时识别段落
  Future<TranscriptSegment> appendSegment(TranscriptSegment segment) async {
    final Database db = await _dbHelper.database;
    final int id = await db.insert('transcript_segments', segment.toMap());
    return segment.copyWith(id: id);
  }

  /// 更新录音完成状态与精确总时长
  Future<void> updateMemoStatusAndDuration({
    required String memoId,
    required MemoStatus status,
    required int durationSec,
  }) async {
    final Database db = await _dbHelper.database;
    await db.update(
      'memos',
      <String, Object?>{
        'status': status.dbValue,
        'duration_sec': durationSec,
      },
      where: 'id = ?',
      whereArgs: <Object?>[memoId],
    );
  }

  /// 内联更新录音标题
  Future<void> updateMemoTitle(String memoId, String newTitle) async {
    final String trimmed = newTitle.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final Database db = await _dbHelper.database;
    await db.update(
      'memos',
      <String, Object?>{'title': trimmed},
      where: 'id = ?',
      whereArgs: <Object?>[memoId],
    );
  }

  /// 内联更新单个段落文本（修正错别字，失焦自动保存）
  Future<void> updateSegmentText(int segmentId, String newText) async {
    final Database db = await _dbHelper.database;
    await db.update(
      'transcript_segments',
      <String, Object?>{'text': newText},
      where: 'id = ?',
      whereArgs: <Object?>[segmentId],
    );
  }

  /// 删除记录（外键自动级联删除所有段落）并同步清理本地音频文件
  Future<void> deleteMemo(String memoId, {bool deleteAudioFile = true}) async {
    final Database db = await _dbHelper.database;
    String? audioPath;
    if (deleteAudioFile) {
      final List<Map<String, Object?>> rows = await db.query(
        'memos',
        columns: <String>['audio_path'],
        where: 'id = ?',
        whereArgs: <Object?>[memoId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        audioPath = rows.first['audio_path'] as String?;
      }
    }

    await db.delete('memos', where: 'id = ?', whereArgs: <Object?>[memoId]);

    if (deleteAudioFile && audioPath != null && audioPath.isNotEmpty) {
      final File file = File(audioPath);
      if (file.existsSync()) {
        try {
          await file.delete();
        } catch (_) {
          // 忽略文件已被外部清理的情况
        }
      }
    }
  }
}
