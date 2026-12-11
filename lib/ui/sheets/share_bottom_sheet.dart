import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/memo.dart';
import '../../providers/core_providers.dart';
import '../../services/share_export_service.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 底部抽屉 3：统一「分享与导出」抽屉（去重合并：支持纯文本 / Markdown / SRT 字幕，可直存手机 Download 或转发至应用）
class ShareBottomSheet extends ConsumerStatefulWidget {
  const ShareBottomSheet({
    super.key,
    required this.memo,
  });

  final Memo memo;

  @override
  ConsumerState<ShareBottomSheet> createState() => _ShareBottomSheetState();
}

class _ShareBottomSheetState extends ConsumerState<ShareBottomSheet> {
  ShareTextFormat _format = ShareTextFormat.markdown;
  bool _isSavingFile = false;

  static const Map<ShareTextFormat, String> _shortTabLabels =
      <ShareTextFormat, String>{
    ShareTextFormat.plain: '纯文本',
    ShareTextFormat.markdown: 'Markdown',
    ShareTextFormat.srt: 'SRT 字幕',
  };

  Future<void> _handleSaveToDownloads() async {
    if (_isSavingFile) {
      return;
    }
    setState(() => _isSavingFile = true);
    final ShareExportService svc = ref.read(shareExportServiceProvider);
    try {
      final String savedPath =
          await svc.saveToDownloads(widget.memo, _format);
      if (mounted) {
        Navigator.of(context).pop();
      }
      ref.read(toastProvider.notifier).show('已保存至 $savedPath');
    } catch (_) {
      // 桌面或测试环境回退至本地临时目录导出
      final file = await svc.exportMarkdownFile(
        widget.memo,
        invokeSystemShare: false,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
      ref.read(toastProvider.notifier).show('已导出至 ${file.path}');
    } finally {
      if (mounted) {
        setState(() => _isSavingFile = false);
      }
    }
  }

  Future<void> _handleShareTarget(String targetName) async {
    final ShareExportService svc = ref.read(shareExportServiceProvider);
    Navigator.of(context).pop();
    ref
        .read(toastProvider.notifier)
        .show('已按「${_format.label}」复制并唤起$targetName分享');
    try {
      await svc.shareMemoText(memo: widget.memo, format: _format);
    } catch (_) {
      final String text = svc.formatMemoText(widget.memo, _format);
      await svc.copyToClipboard(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final ShareExportService svc = ref.watch(shareExportServiceProvider);
    final int charCount = svc.countCharacters(widget.memo, _format);
    final String fileNamePreview =
        '${ShareExportService.sanitizeFileName(widget.memo.title)}.${_format.extension}';
    final String saveBtnLabel = Platform.isIOS
        ? '保存至 iPhone「文件」($fileNamePreview)'
        : '保存至手机 Download ($fileNamePreview)';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '分享与导出',
                  style: VoxTraceTypography.sans(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '选择格式后可直存手机文件或转发至应用',
                  style: VoxTraceTypography.sans(
                    fontSize: 12,
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
            Text(
              '$charCount 字',
              style: VoxTraceTypography.mono(
                fontSize: 11.5,
                color: colors.textTertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // 三格式胶囊分段切换器（纯文本 / Markdown / SRT 字幕）
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: colors.bgApp,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.borderCard),
          ),
          child: Row(
            children: ShareTextFormat.values.map((ShareTextFormat fmt) {
              final bool active = _format == fmt;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _format = fmt),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: active ? colors.bgCard : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: active
                          ? Border.all(color: colors.borderCard, width: 0.8)
                          : null,
                    ),
                    child: Text(
                      _shortTabLabels[fmt] ?? fmt.label,
                      textAlign: TextAlign.center,
                      style: VoxTraceTypography.sans(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color:
                            active ? colors.textPrimary : colors.textSecondary,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        // 本地文件直存入口（不弹系统分享框，直接落盘 Download/VoxTrace/）
        SizedBox(
          height: 46,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: colors.btnContrastBg,
              foregroundColor: colors.btnContrastText,
              shape: const StadiumBorder(),
            ),
            onPressed: _isSavingFile ? null : _handleSaveToDownloads,
            icon: const Icon(Icons.download_done_rounded, size: 17),
            label: Text(
              saveBtnLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VoxTraceTypography.sans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.btnContrastText,
                height: 1.2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '或直接转发文本至应用',
          style: VoxTraceTypography.sans(
            fontSize: 11.5,
            color: colors.textTertiary,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 8),
        // 6 宫格目标应用快捷网格
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.24,
          children: <Widget>[
            _ShareTargetTile(
              label: '微信',
              iconBg: const Color.fromRGBO(7, 193, 96, 0.14),
              iconColor: const Color(0xFF07C160),
              icon: Icons.chat_bubble_outline_rounded,
              onTap: () => _handleShareTarget('微信'),
            ),
            _ShareTargetTile(
              label: '飞书',
              iconBg: const Color.fromRGBO(51, 112, 255, 0.14),
              iconColor: const Color(0xFF3370FF),
              icon: Icons.send_outlined,
              onTap: () => _handleShareTarget('飞书'),
            ),
            _ShareTargetTile(
              label: '钉钉',
              iconBg: const Color.fromRGBO(0, 137, 255, 0.14),
              iconColor: const Color(0xFF0089FF),
              icon: Icons.bolt_rounded,
              onTap: () => _handleShareTarget('钉钉'),
            ),
            _ShareTargetTile(
              label: 'Notion',
              iconBg: colors.btnMutedBg,
              iconColor: colors.textPrimary,
              monogram: 'N',
              onTap: () => _handleShareTarget('Notion'),
            ),
            _ShareTargetTile(
              label: '备忘录',
              iconBg: const Color.fromRGBO(245, 158, 11, 0.14),
              iconColor: const Color(0xFFF59E0B),
              icon: Icons.description_outlined,
              onTap: () => _handleShareTarget('备忘录'),
            ),
            _ShareTargetTile(
              label: '系统分享',
              iconBg: colors.privacyBg,
              iconColor: colors.privacyText,
              icon: Icons.share_outlined,
              onTap: () => _handleShareTarget('系统'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 42,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.bgApp,
              foregroundColor: colors.textSecondary,
              side: BorderSide(color: colors.borderCard),
              shape: const StadiumBorder(),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              '取消',
              style: VoxTraceTypography.sans(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
                height: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareTargetTile extends StatelessWidget {
  const _ShareTargetTile({
    required this.label,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
    this.icon,
    this.monogram,
  });

  final String label;
  final Color iconBg;
  final Color iconColor;
  final IconData? icon;
  final String? monogram;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: colors.bgApp,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.borderCard),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: monogram != null
                  ? Text(
                      monogram!,
                      style: VoxTraceTypography.mono(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: iconColor,
                      ),
                    )
                  : Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: VoxTraceTypography.sans(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
