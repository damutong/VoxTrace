import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/memo.dart';
import '../../models/transcript_segment.dart';
import '../../providers/detail_provider.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';
import '../sheets/share_bottom_sheet.dart';
import '../widgets/bottom_sheet_shell.dart';
import 'mini_audio_player.dart';
import 'transcript_segment_tile.dart';

/// 页面 3：转写结果页（极简播放器 + 紧凑 SRT 同行时间戳/内联改字 + 去重双按钮底栏）
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({
    super.key,
    required this.memoId,
  });

  final String memoId;

  static Route<void> route({required String memoId}) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => DetailScreen(memoId: memoId),
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        final CurvedAnimation curved = CurvedAnimation(
          parent: animation,
          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  late final TextEditingController _titleController;
  late final FocusNode _titleFocusNode;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _titleFocusNode = FocusNode()
      ..addListener(() {
        if (!_titleFocusNode.hasFocus) {
          ref.read(detailProvider.notifier).updateTitleInline(
                _titleController.text,
                immediate: true,
              );
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(detailProvider.notifier).openMemo(widget.memoId);
    });
  }

  @override
  void dispose() {
    _titleFocusNode.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _openShareAndExportSheet(Memo memo) {
    FocusScope.of(context).unfocus();
    showVoxTraceBottomSheet<void>(
      context: context,
      builder: (_) => ShareBottomSheet(memo: memo),
    );
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final DetailUiState detailState = ref.watch(detailProvider);
    final Memo? memo = detailState.memo;
    final double bottomSafe = MediaQuery.paddingOf(context).bottom;

    if (memo != null &&
        !_titleFocusNode.hasFocus &&
        _titleController.text != memo.title) {
      _titleController.text = memo.title;
    }

    final bool wideTimestamp = (memo?.durationSec ?? 0) >= 3600;

    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          ref.read(detailProvider.notifier).stopPlaybackOnExit();
        }
      },
      child: Scaffold(
        backgroundColor: colors.bgApp,
        body: SafeArea(
          bottom: false,
          child: detailState.isLoading || memo == null
              ? Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.textTertiary,
                    ),
                  ),
                )
              : Stack(
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // 顶部导航栏：返回 + 可直接编辑标题（去除右上角重复分享按钮，保持极简对称）
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bgApp,
                            border: Border(
                              bottom: BorderSide(
                                color: colors.borderCard,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: Icon(
                                  Icons.chevron_left_rounded,
                                  size: 26,
                                  color: colors.textPrimary,
                                ),
                                tooltip: '返回列表',
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _titleController,
                                  focusNode: _titleFocusNode,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  onChanged: (String val) => ref
                                      .read(detailProvider.notifier)
                                      .updateTitleInline(val),
                                  style: VoxTraceTypography.sans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                    height: 1.35,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    contentPadding:
                                        EdgeInsets.symmetric(vertical: 4),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 48),
                            ],
                          ),
                        ),
                        // 极简音频播放器栏
                        MiniAudioPlayer(
                          snapshot: detailState.playback,
                          onTogglePlay: () => ref
                              .read(detailProvider.notifier)
                              .togglePlayPause(),
                          onSeekFraction: (double f) => ref
                              .read(detailProvider.notifier)
                              .seekToFraction(f),
                          onCycleSpeed: () => ref
                              .read(detailProvider.notifier)
                              .cyclePlaybackSpeed(),
                        ),
                        // 紧凑 SRT 字幕阅读与内联编辑区
                        Expanded(
                          child: ListView.builder(
                            padding: EdgeInsets.fromLTRB(
                              14,
                              12,
                              14,
                              104 + bottomSafe,
                            ),
                            itemCount: memo.segments.length + 1,
                            itemBuilder: (BuildContext context, int idx) {
                              if (idx == 0) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(8, 0, 8, 8),
                                  child: Text(
                                    '点击左侧时间戳跳转播放 · 点击正文微调错别字',
                                    style: VoxTraceTypography.sans(
                                      fontSize: 11.5,
                                      color: colors.textTertiary,
                                      height: 1.35,
                                    ),
                                  ),
                                );
                              }
                              final int segIndex = idx - 1;
                              final TranscriptSegment seg =
                                  memo.segments[segIndex];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: TranscriptSegmentTile(
                                  key: ValueKey<String>(
                                    '${memo.id}_${seg.id ?? segIndex}',
                                  ),
                                  segment: seg,
                                  wideTimestamp: wideTimestamp,
                                  isHighlighted:
                                      detailState.activeSegmentIndex ==
                                          segIndex,
                                  onTimestampTap: () => ref
                                      .read(detailProvider.notifier)
                                      .jumpToSegment(segIndex),
                                  onTextChanged: (String txt) => ref
                                      .read(detailProvider.notifier)
                                      .updateSegmentTextInline(segIndex, txt),
                                  onEditCompleted: (String txt) => ref
                                      .read(detailProvider.notifier)
                                      .updateSegmentTextInline(
                                        segIndex,
                                        txt,
                                        immediate: true,
                                      ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    // 底部毛玻璃双按钮操作栏（复制全文 + 分享与导出，彻底消除功能重复）
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ClipRect(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: Container(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              12,
                              16,
                              18 + bottomSafe,
                            ),
                            decoration: BoxDecoration(
                              color: colors.dockBg,
                              border: Border(
                                top: BorderSide(
                                  color: colors.borderCard,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: SizedBox(
                                    height: 45,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: colors.bgCard,
                                        foregroundColor: colors.textPrimary,
                                        side: BorderSide(
                                          color: colors.borderCard,
                                        ),
                                        shape: const StadiumBorder(),
                                      ),
                                      onPressed: () => ref
                                          .read(detailProvider.notifier)
                                          .copyAllPlainText(),
                                      icon: Icon(
                                        detailState.copiedBannerActive
                                            ? Icons.check_rounded
                                            : Icons.copy_rounded,
                                        size: 15,
                                        color: detailState.copiedBannerActive
                                            ? colors.privacyText
                                            : colors.textPrimary,
                                      ),
                                      label: Text(
                                        detailState.copiedBannerActive
                                            ? '已复制'
                                            : '复制全文',
                                        style: VoxTraceTypography.sans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: detailState.copiedBannerActive
                                              ? colors.privacyText
                                              : colors.textPrimary,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 45,
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: colors.btnContrastBg,
                                        foregroundColor: colors.btnContrastText,
                                        shape: const StadiumBorder(),
                                      ),
                                      onPressed: () =>
                                          _openShareAndExportSheet(memo),
                                      icon: const Icon(
                                        Icons.ios_share_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        '分享与导出',
                                        style: VoxTraceTypography.sans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: colors.btnContrastText,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
