import 'package:flutter/material.dart';

import '../../models/transcript_segment.dart';
import '../../services/share_export_service.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// SRT 紧凑字幕行：左侧等宽时间戳（点击跳转）+ 右侧正文同行对齐（点击直接内联改字，失焦落库）
class TranscriptSegmentTile extends StatefulWidget {
  const TranscriptSegmentTile({
    super.key,
    required this.segment,
    required this.isHighlighted,
    required this.onTimestampTap,
    required this.onTextChanged,
    required this.onEditCompleted,
    this.wideTimestamp = false,
  });

  final TranscriptSegment segment;
  final bool isHighlighted;
  final VoidCallback onTimestampTap;
  final ValueChanged<String> onTextChanged;
  final ValueChanged<String> onEditCompleted;

  /// 音频超过 1 小时时时间戳为 HH:MM:SS，需加宽左列
  final bool wideTimestamp;

  @override
  State<TranscriptSegmentTile> createState() => _TranscriptSegmentTileState();
}

class _TranscriptSegmentTileState extends State<TranscriptSegmentTile> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.segment.text);
    _focusNode = FocusNode()
      ..addListener(() {
        if (!mounted) {
          return;
        }
        setState(() => _hasFocus = _focusNode.hasFocus);
        if (!_focusNode.hasFocus) {
          widget.onEditCompleted(_controller.text);
        }
      });
  }

  @override
  void didUpdateWidget(covariant TranscriptSegmentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && widget.segment.text != _controller.text) {
      _controller.text = widget.segment.text;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final Color rowBg = _hasFocus
        ? colors.bgCard
        : (widget.isHighlighted ? colors.highlightBg : Colors.transparent);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
      decoration: BoxDecoration(
        color: rowBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _hasFocus ? colors.borderCard : Colors.transparent,
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTimestampTap,
            child: SizedBox(
              width: widget.wideTimestamp ? 60 : 42,
              child: Padding(
                // 与正文首行基线对齐（15px * 1.55 行高）
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  VoxTraceFormatters.formatDuration(
                    widget.segment.startSec.round(),
                  ),
                  style: VoxTraceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: widget.isHighlighted
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: widget.isHighlighted
                        ? colors.accent
                        : colors.textTertiary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              maxLines: null,
              onChanged: widget.onTextChanged,
              style: VoxTraceTypography.sans(
                fontSize: 15,
                color: colors.textPrimary,
                height: 1.55,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
