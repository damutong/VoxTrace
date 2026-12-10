import 'package:flutter/material.dart';

import '../../models/memo.dart';
import '../../services/share_export_service.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 首页单条离线转写卡片（16px 圆角 + 1px 极细描边 + 左滑确认删除，复刻 .memo-card）
class MemoCard extends StatelessWidget {
  const MemoCard({
    super.key,
    required this.memo,
    required this.onTap,
    required this.onConfirmDelete,
  });

  final Memo memo;
  final VoidCallback onTap;
  final Future<void> Function() onConfirmDelete;

  Future<bool?> _showDeleteConfirmDialog(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    return showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: colors.bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: colors.borderCard),
          ),
          title: Text(
            '删除本地转写记录？',
            style: VoxTraceTypography.sans(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
              height: 1.35,
            ),
          ),
          content: Text(
            '「${memo.title}」的本地录音文件与转写文字将从手机彻底移除且无法恢复。',
            style: VoxTraceTypography.sans(
              fontSize: 13.5,
              color: colors.textSecondary,
              height: 1.55,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                '取消',
                style: VoxTraceTypography.sans(
                  fontSize: 13.5,
                  color: colors.textSecondary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                '确认删除',
                style: VoxTraceTypography.sans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.accent,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final Color statusDotColor = switch (memo.status) {
      MemoStatus.done => colors.privacyText,
      MemoStatus.transcribing => colors.warnText,
      MemoStatus.failed => colors.accent,
    };
    final String statusSuffix = switch (memo.status) {
      MemoStatus.done => '${memo.segmentCount} 段 · 已离线转写',
      MemoStatus.transcribing => '正在本机转写…',
      MemoStatus.failed => '转写未完成',
    };

    return Dismissible(
      key: ValueKey<String>(memo.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _showDeleteConfirmDialog(context),
      onDismissed: (_) => onConfirmDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
      child: Material(
        color: colors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.borderCard, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusDotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        memo.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VoxTraceTypography.sans(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      VoxTraceFormatters.formatDuration(memo.durationSec),
                      style: VoxTraceTypography.mono(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  memo.previewText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VoxTraceTypography.sans(
                    fontSize: 13,
                    color: colors.textSecondary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      VoxTraceFormatters.formatRelativeDate(memo.createdAtMs),
                      style: VoxTraceTypography.sans(
                        fontSize: 11.5,
                        color: colors.textTertiary,
                        height: 1.3,
                      ),
                    ),
                    Text(
                      statusSuffix,
                      style: VoxTraceTypography.mono(
                        fontSize: 11.5,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
