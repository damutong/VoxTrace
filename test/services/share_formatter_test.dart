import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxtrace/models/memo.dart';
import 'package:voxtrace/models/transcript_segment.dart';
import 'package:voxtrace/services/share_export_service.dart';

void main() {
  group('ShareExportService 双格式排版、字数统计与 .md 导出测试', () {
    const ShareExportService service = ShareExportService();
    final DateTime fixedNow = DateTime(2026, 12, 10, 15, 0);
    final Memo sampleMemo = Memo(
      id: 'memo-share-1',
      title: 'Q4 产品复盘周会',
      createdAtMs: DateTime(2026, 12, 10, 14, 20).millisecondsSinceEpoch,
      durationSec: 1842,
      audioPath: '',
      sourceType: MemoSourceType.record,
      status: MemoStatus.done,
      segments: const <TranscriptSegment>[
        TranscriptSegment(
          memoId: 'memo-share-1',
          startSec: 8,
          text: '大家下午好，今天主要复盘留存数据。',
          sortOrder: 0,
        ),
        TranscriptSegment(
          memoId: 'memo-share-1',
          startSec: 125,
          text: '纯本地离线方案是核心卖点。',
          sortOrder: 1,
        ),
      ],
    );

    test('仅纯文本格式与带时间戳 Markdown 格式严格对齐原型模板', () {
      final String plain = service.formatMemoText(
        sampleMemo,
        ShareTextFormat.plain,
        nowOverride: fixedNow,
      );
      expect(
        plain,
        'Q4 产品复盘周会\n\n大家下午好，今天主要复盘留存数据。\n\n纯本地离线方案是核心卖点。',
      );

      final String md = service.formatMemoText(
        sampleMemo,
        ShareTextFormat.markdown,
        nowOverride: fixedNow,
      );
      expect(
        md,
        '# Q4 产品复盘周会\n\n> 今天 14:20 · 聆微离线转写\n\n'
        '- **00:08** 大家下午好，今天主要复盘留存数据。\n'
        '- **02:05** 纯本地离线方案是核心卖点。',
      );
      expect(
        service.countCharacters(sampleMemo, ShareTextFormat.markdown) >
            service.countCharacters(sampleMemo, ShareTextFormat.plain),
        isTrue,
      );

      final String srt = service.formatMemoText(
        sampleMemo,
        ShareTextFormat.srt,
        nowOverride: fixedNow,
      );
      expect(srt, contains('1\n00:00:08,000 --> 00:02:05,000\n大家下午好'));
      expect(srt, contains('2\n00:02:05,000 --> 00:30:42,000\n纯本地离线方案'));
    });

    test('导出本地 [标题].md 文件并过滤非法文件名字符', () async {
      final Directory tmp =
          await Directory.systemTemp.createTemp('voxtrace_export_test_');
      try {
        final File mdFile = await service.exportMarkdownFile(
          sampleMemo.copyWith(title: '周会/纪要:2026*12?'),
          targetDirOverride: tmp,
          invokeSystemShare: false,
        );
        expect(mdFile.existsSync(), isTrue);
        expect(mdFile.path.endsWith('周会_纪要_2026_12_.md'), isTrue);
        final String content = await mdFile.readAsString();
        expect(content, contains('- **00:08** 大家下午好'));
      } finally {
        await tmp.delete(recursive: true);
      }
    });
  });
}
