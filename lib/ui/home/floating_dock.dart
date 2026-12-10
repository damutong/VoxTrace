import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 底部居中毛玻璃悬浮操作坞（左：导入 ｜ 中：64px 朱砂红录音主钮 ｜ 右：关于，复刻 .floating-dock）
class FloatingDock extends StatefulWidget {
  const FloatingDock({
    super.key,
    required this.onImportTap,
    required this.onRecordTap,
    required this.onAboutTap,
    this.isImporting = false,
  });

  final VoidCallback onImportTap;
  final VoidCallback onRecordTap;
  final VoidCallback onAboutTap;
  final bool isImporting;

  @override
  State<FloatingDock> createState() => _FloatingDockState();
}

class _FloatingDockState extends State<FloatingDock> {
  bool _recordPressed = false;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final double bottomSafe = MediaQuery.paddingOf(context).bottom;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 20 + (bottomSafe > 0 ? bottomSafe * 0.5 : 4),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              decoration: BoxDecoration(
                color: colors.dockBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.dockBorder, width: 1),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 32,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _DockSideButton(
                    icon: widget.isImporting
                        ? Icons.hourglass_top_rounded
                        : Icons.upload_rounded,
                    label: '导入',
                    onTap: widget.onImportTap,
                  ),
                  const SizedBox(width: 24),
                  // 直径 64px 全屏唯一高饱和朱砂红麦克风主按钮
                  GestureDetector(
                    onTapDown: (_) => setState(() => _recordPressed = true),
                    onTapCancel: () => setState(() => _recordPressed = false),
                    onTapUp: (_) {
                      setState(() => _recordPressed = false);
                      widget.onRecordTap();
                    },
                    child: AnimatedScale(
                      scale: _recordPressed ? 0.94 : 1.0,
                      duration: const Duration(milliseconds: 160),
                      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: _recordPressed
                              ? colors.accentHover
                              : colors.accent,
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: colors.accent.withValues(alpha: 0.35),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.mic_none_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  _DockSideButton(
                    icon: Icons.info_outline_rounded,
                    label: '关于',
                    onTap: widget.onAboutTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockSideButton extends StatelessWidget {
  const _DockSideButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    return InkResponse(
      onTap: onTap,
      radius: 26,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 20, color: colors.textSecondary),
            const SizedBox(height: 2),
            Text(
              label,
              style: VoxTraceTypography.sans(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
