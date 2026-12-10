import 'package:flutter/material.dart';

import '../../models/transcript_segment.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 实时转写字幕滚动区（高 156px，上下边缘带 ShaderMask 渐隐遮罩，自动滚至最新识别句）
class LiveTranscriptView extends StatefulWidget {
  const LiveTranscriptView({
    super.key,
    required this.segments,
  });

  final List<TranscriptSegment> segments;

  @override
  State<LiveTranscriptView> createState() => _LiveTranscriptViewState();
}

class _LiveTranscriptViewState extends State<LiveTranscriptView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant LiveTranscriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.segments.length != oldWidget.segments.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;

    return SizedBox(
      height: 156,
      width: double.infinity,
      child: ShaderMask(
        shaderCallback: (Rect bounds) {
          return const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: <double>[0.0, 0.20, 0.80, 1.0],
            colors: <Color>[
              Colors.transparent,
              Colors.black,
              Colors.black,
              Colors.transparent,
            ],
          ).createShader(bounds);
        },
        blendMode: BlendMode.dstIn,
        child: widget.segments.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    '请开始说话，文字将离线实时生成…',
                    textAlign: TextAlign.center,
                    style: VoxTraceTypography.sans(
                      fontSize: 13.5,
                      color: colors.textSecondary.withValues(alpha: 0.65),
                      height: 1.6,
                    ),
                  ),
                ),
              )
            : ListView.separated(
                controller: _scrollController,
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
                itemCount: widget.segments.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  final TranscriptSegment seg = widget.segments[index];
                  final bool isLatest = index == widget.segments.length - 1;
                  return Text(
                    seg.text,
                    textAlign: TextAlign.center,
                    style: VoxTraceTypography.sans(
                      fontSize: 15,
                      fontWeight:
                          isLatest ? FontWeight.w500 : FontWeight.w400,
                      color: isLatest
                          ? colors.textPrimary
                          : colors.textSecondary,
                      height: 1.65,
                    ),
                  );
                },
              ),
      ),
    );
  }
}
