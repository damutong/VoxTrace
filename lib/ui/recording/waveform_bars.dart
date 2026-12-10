import 'package:flutter/material.dart';

import '../../theme/voxtrace_colors.dart';

/// 30 根极细圆角动态朱砂红声波条（高 76px，单条宽 3px，间距 4px，复刻 #waveform）
class WaveformBars extends StatelessWidget {
  const WaveformBars({
    super.key,
    required this.heights,
    required this.isPaused,
  });

  final List<double> heights;
  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final List<double> bars = heights.length == 30
        ? heights
        : List<double>.filled(30, isPaused ? 6.0 : 8.0);

    return SizedBox(
      height: 76,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(bars.length, (int idx) {
            final double targetHeight =
                isPaused ? 6.0 : bars[idx].clamp(6.0, 62.0);
            return Padding(
              padding: EdgeInsets.only(right: idx == bars.length - 1 ? 0 : 4),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 135),
                curve: Curves.easeOut,
                width: 3,
                height: targetHeight,
                decoration: BoxDecoration(
                  color: isPaused
                      ? colors.accent.withValues(alpha: 0.45)
                      : colors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
