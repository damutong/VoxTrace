import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/core_providers.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 顶部居中胶囊轻提示（1:1 复刻原型 .app-toast，替代厚重的默认 Material SnackBar）
class VoxTraceToastOverlay extends ConsumerWidget {
  const VoxTraceToastOverlay({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ToastState toast = ref.watch(toastProvider);
    final VoxTraceColors colors = context.vtColors;
    final double topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      children: <Widget>[
        child,
        Positioned(
          top: topInset + 14,
          left: 20,
          right: 20,
          child: IgnorePointer(
            child: Center(
              child: AnimatedSlide(
                offset: toast.visible ? Offset.zero : const Offset(0, -0.35),
                duration: const Duration(milliseconds: 220),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                child: AnimatedOpacity(
                  opacity: toast.visible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.btnContrastBg,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Text(
                      toast.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: VoxTraceTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: colors.btnContrastText,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
