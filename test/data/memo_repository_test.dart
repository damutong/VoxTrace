import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:voxtrace/data/database_helper.dart';
import 'package:voxtrace/data/memo_repository.dart';
import 'package:voxtrace/models/memo.dart';
import 'package:voxtrace/models/transcript_segment.dart';
import 'package:voxtrace/services/audio/wav_file_writer.dart';

void main() {
  sqfliteFfiInit();

  group('MemoRepository SQLite CRUD、外键级联删除与孤儿录音自愈测试', () {
    late Directory tempDir;
    late DatabaseHelper dbHelper;
    late MemoRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('voxtrace_db_test_');
      dbHelper = DatabaseHelper(
        factoryOverride: databaseFactoryFfi,
        customDbPath: p.join(tempDir.path, 'test_voxtrace.db'),
      );
      repo = MemoRepository(dbHelper: dbHelper);
    });

    tearDown(() async {
      await dbHelper.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('保存记录、内联修改标题/错别字与外键级联删除', () async {
      final File audioFile = File(p.join(tempDir.path, 'sample.wav'));
      await audioFile.writeAsBytes(Uint8List(128));

      final Memo memo = Memo(
        id: 'm1',
        title: '初始会议标题',
        createdAtMs: 1700000000000,
        durationSec: 120,
        audioPath: audioFile.path,
        sourceType: MemoSourceType.record,
        status: MemoStatus.done,
        segments: const <TranscriptSegment>[
          TranscriptSegment(
            memoId: 'm1',
            startSec: 5.0,
            text: '第一段原文本',
            sortOrder: 0,
          ),
          TranscriptSegment(
            memoId: 'm1',
            startSec: 28.0,
            text: '第二段原文本',
            sortOrder: 1,
          ),
        ],
      );

      await repo.saveMemoWithSegments(memo);
      final Memo? fetched = await repo.getMemoWithSegments('m1');
      expect(fetched, isNotNull);
      expect(fetched!.segments.length, 2);

      // 内联编辑标题与段落文本
      await repo.updateMemoTitle('m1', '修订后的复盘纪要');
      await repo.updateSegmentText(fetched.segments.first.id!, '修正错别字后的第一段');

      final Memo? updated = await repo.getMemoWithSegments('m1');
      expect(updated!.title, '修订后的复盘纪要');
      expect(updated.segments.first.text, '修正错别字后的第一段');

      // 删除记录：验证数据库外键级联删除段落且物理音频文件被清理
      await repo.deleteMemo('m1');
      expect(await repo.getMemoWithSegments('m1'), isNull);
      expect(audioFile.existsSync(), isFalse);

      final Database rawDb = await dbHelper.database;
      final List<Map<String, Object?>> orphanSegs =
          await rawDb.query('transcript_segments');
      expect(orphanSegs, isEmpty);
    });

    test('冷启动自动修复遗留的 transcribing 孤儿录音记录并恢复 WAV 时长', () async {
      final File orphanWav = File(p.join(tempDir.path, 'orphan.wav'));
      final BytesBuilder builder = BytesBuilder()
        ..add(WavFileWriter.buildWavHeader(pcmDataLength: 0))
        ..add(Uint8List(32000 * 4)); // 4 秒音频
      await orphanWav.writeAsBytes(builder.toBytes(), flush: true);

      await repo.createPendingMemo(
        Memo(
          id: 'orphan_1',
          title: '断电中断的会议',
          createdAtMs: 1700000500000,
          durationSec: 0,
          audioPath: orphanWav.path,
          sourceType: MemoSourceType.record,
          status: MemoStatus.transcribing,
        ),
      );
      await repo.appendSegment(
        const TranscriptSegment(
          memoId: 'orphan_1',
          startSec: 1.0,
          text: '断电前已实时落盘的句子',
          sortOrder: 0,
        ),
      );

      final int recoveredCount = await repo.recoverInterruptedMemos();
      expect(recoveredCount, 1);

      final Memo? recovered = await repo.getMemoWithSegments('orphan_1');
      expect(recovered, isNotNull);
      expect(recovered!.status, MemoStatus.done);
      expect(recovered.durationSec, 4);
      expect(recovered.segments.single.text, '断电前已实时落盘的句子');
    });
  });
}
