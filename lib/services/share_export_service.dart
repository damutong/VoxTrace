import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/memo.dart';
import '../models/transcript_segment.dart';

enum ShareTextFormat {
  plain('plain', '仅纯文本', 'txt', 'text/plain'),
  markdown('markdown', '带时间戳 Markdown', 'md', 'text/markdown'),
  srt('srt', 'SRT 字幕', 'srt', 'application/x-subrip');

  const ShareTextFormat(this.id, this.label, this.extension, this.mimeType);
  final String id;
  final String label;
  final String extension;
  final String mimeType;
}

/// 时间戳、计时器与日期格式化工具（配合等宽字体使用）
class VoxTraceFormatters {
  const VoxTraceFormatters._();

  /// 格式化段落时间戳或卡片时长（如 `02:48` / `30:42` / `01:12:08`）
  static String formatDuration(int totalSeconds) {
    final int s = totalSeconds < 0 ? 0 : totalSeconds;
    final int hrs = s ~/ 3600;
    final int mins = (s % 3600) ~/ 60;
    final int rem = s % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:'
          '${mins.toString().padLeft(2, '0')}:'
          '${rem.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  /// 录音专注页超大计时器固定 `HH:MM:SS` 格式（如 `00:12:08`）
  static String formatTimer(int totalSeconds) {
    final int s = totalSeconds < 0 ? 0 : totalSeconds;
    final int hrs = s ~/ 3600;
    final int mins = (s % 3600) ~/ 60;
    final int rem = s % 60;
    return '${hrs.toString().padLeft(2, '0')}:'
        '${mins.toString().padLeft(2, '0')}:'
        '${rem.toString().padLeft(2, '0')}';
  }

  /// 首页卡片人性化日期展示（今天 HH:mm / 昨天 HH:mm / MM月dd日）
  static String formatRelativeDate(int createdAtMs, {DateTime? nowOverride}) {
    final DateTime dt = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
    final DateTime now = nowOverride ?? DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final DateTime yesterdayStart =
        todayStart.subtract(const Duration(days: 1));

    final String hm =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    if (!dt.isBefore(todayStart)) {
      return '今天 $hm';
    }
    if (!dt.isBefore(yesterdayStart)) {
      return '昨天 $hm';
    }
    if (dt.year == now.year) {
      return '${dt.month.toString().padLeft(2, '0')}月${dt.day.toString().padLeft(2, '0')}日';
    }
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

/// 双格式（纯文本 / 带时间戳 Markdown）排版、字数统计、复制与 `.md` 文件导出服务
/// 1:1 对齐 specs/voxtrace_ui.html:1440-1453
class ShareExportService {
  const ShareExportService();

  static const MethodChannel _fileSaverChannel =
      MethodChannel('com.voxtrace.app/file_saver');

  /// SRT 时间码 `HH:MM:SS,mmm`
  static String formatSrtTimestamp(double seconds) {
    final int totalMs = (seconds < 0 ? 0 : seconds * 1000).round();
    final int h = totalMs ~/ 3600000;
    final int m = (totalMs % 3600000) ~/ 60000;
    final int s = (totalMs % 60000) ~/ 1000;
    final int ms = totalMs % 1000;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')},'
        '${ms.toString().padLeft(3, '0')}';
  }

  /// 标准 SRT：每段结束时间取下一段起始（最后一段取音频总时长，至少 +2s）
  String formatSrt(Memo memo) {
    final List<TranscriptSegment> segs = memo.segments;
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < segs.length; i++) {
      final double start = segs[i].startSec;
      double end = i + 1 < segs.length
          ? segs[i + 1].startSec
          : memo.durationSec.toDouble();
      if (end <= start) {
        end = start + 2.0;
      }
      sb
        ..writeln(i + 1)
        ..writeln('${formatSrtTimestamp(start)} --> ${formatSrtTimestamp(end)}')
        ..writeln(segs[i].text.trim())
        ..writeln();
    }
    return sb.toString().trimRight();
  }

  String formatMemoText(
    Memo memo,
    ShareTextFormat format, {
    DateTime? nowOverride,
  }) {
    final List<TranscriptSegment> segs = memo.segments;
    if (format == ShareTextFormat.srt) {
      return formatSrt(memo);
    }
    if (format == ShareTextFormat.markdown) {
      final String dateStr = VoxTraceFormatters.formatRelativeDate(
        memo.createdAtMs,
        nowOverride: nowOverride,
      );
      final String body = segs
          .map(
            (TranscriptSegment s) =>
                '- **${VoxTraceFormatters.formatDuration(s.startSec.round())}** ${s.text}',
          )
          .join('\n');
      return '# ${memo.title}\n\n> $dateStr · 聆微离线转写\n\n$body';
    }
    final String plainBody =
        segs.map((TranscriptSegment s) => s.text).join('\n\n');
    return '${memo.title}\n\n$plainBody';
  }

  int countCharacters(Memo memo, ShareTextFormat format) {
    return formatMemoText(memo, format).characters.length;
  }

  Future<void> copyToClipboard(String text, {bool withHaptic = true}) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (withHaptic) {
      await HapticFeedback.lightImpact();
    }
  }

  /// 转发文本至目标应用（同步复制剪贴板兜底，再拉起原生系统分享面板）
  Future<void> shareMemoText({
    required Memo memo,
    required ShareTextFormat format,
  }) async {
    final String content = formatMemoText(memo, format);
    if (content.trim().isEmpty) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: content));
    await SharePlus.instance.share(
      ShareParams(
        text: content,
        subject: memo.title,
      ),
    );
  }

  /// 生成合法文件名（过滤 Windows/Android 非法路径字符）
  static String sanitizeFileName(String rawTitle) {
    final String cleaned = rawTitle
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\r\n]+'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? '聆微转写记录' : cleaned;
  }

  /// 直接保存到手机公共 `Download/VoxTrace/` 目录（Android 10+ 走 MediaStore，无需存储权限），返回可读路径
  Future<String> saveToDownloads(Memo memo, ShareTextFormat format) async {
    final String fileName =
        '${sanitizeFileName(memo.title)}.${format.extension}';
    final String content = formatMemoText(memo, format);
    final String? savedPath = await _fileSaverChannel.invokeMethod<String>(
      'saveToDownloads',
      <String, Object?>{
        'fileName': fileName,
        'mimeType': format.mimeType,
        'content': content,
      },
    );
    return savedPath ?? 'Download/VoxTrace/$fileName';
  }

  /// 将记录导出为本地 `[标题].md` 文件（可选唤起系统分享面板）
  Future<File> exportMarkdownFile(
    Memo memo, {
    Directory? targetDirOverride,
    bool invokeSystemShare = true,
  }) async {
    final Directory dir =
        targetDirOverride ?? await getTemporaryDirectory();
    await dir.create(recursive: true);
    final String fileName = '${sanitizeFileName(memo.title)}.md';
    final File outFile = File(p.join(dir.path, fileName));
    final String markdown = formatMemoText(memo, ShareTextFormat.markdown);
    await outFile.writeAsString(markdown, flush: true);

    if (invokeSystemShare) {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile(outFile.path, mimeType: 'text/markdown', name: fileName),
          ],
          subject: memo.title,
        ),
      );
    }
    return outFile;
  }
}
