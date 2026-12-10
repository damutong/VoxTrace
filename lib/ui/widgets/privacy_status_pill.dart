import 'package:flutter/material.dart';

import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 隐私与离线引擎状态胶囊（1:1 复刻原型 .privacy-pill 与 .privacy-pill.warn）
class PrivacyStatusPill extends StatefulWidget {
  const PrivacyStatusPill({
    super.key,
    required this.label,
    this.isWarning = false,
    this.showLockIcon = false,
    this.onTap,
  });

  final String label;
  final bool isWarning;
  final bool showLockIcon;
  final VoidCallback? onTap;

  @override
  State<PrivacyStatusPill> createState() => _PrivacyStatusPillState();
}

class _PrivacyStatusPillState extends State<PrivacyStatusPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final Color bg = widget.isWarning ? colors.warnBg : colors.privacyBg;
    final Color fg = widget.isWarning ? colors.warnText : colors.privacyText;

    final Widget pill = AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.showLockIcon)
              Icon(Icons.lock_outline_rounded, size: 13, color: fg)
            else
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: fg,
                  shape: BoxShape.circle,
                ),
              ),
            const SizedBox(width: 6),
            Text(
              widget.label,
              style: VoxTraceTypography.sans(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: fg,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.onTap == null) {
      return pill;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      child: pill,
    );
  }
}
