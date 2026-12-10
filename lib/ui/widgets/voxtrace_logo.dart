import 'package:flutter/material.dart';

import '../../theme/voxtrace_colors.dart';

/// 聆微 (VoxTrace) 品牌图形标志：淡雅极简「耳廓 · 微语声迹」
/// 线条采用克制的暖炭灰几何细线勾勒外耳廓与内耳弧度，仅在听觉焦点处点缀一颗低饱和度朱砂微点。
class VoxTraceLogoMark extends StatelessWidget {
  const VoxTraceLogoMark({
    super.key,
    this.size = 36,
    this.borderRadius = 11,
    this.showContainer = true,
  });

  final double size;
  final double borderRadius;
  final bool showContainer;

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 淡雅克制笔触：比正文主色稍柔和的石墨灰，微红焦点降饱和融入画面
    final Color strokeColor = isDark
        ? colors.textPrimary.withValues(alpha: 0.84)
        : const Color(0xFF3A3A40);
    final Color waveColor = isDark
        ? colors.textSecondary.withValues(alpha: 0.55)
        : const Color(0xFF8E8E96);
    final Color focalDotColor = colors.accent.withValues(alpha: 0.82);

    final Widget glyph = CustomPaint(
      size: Size.square(size * (showContainer ? 0.60 : 0.86)),
      painter: _EarWaveLogoPainter(
        strokeColor: strokeColor,
        waveColor: waveColor,
        focalDotColor: focalDotColor,
      ),
    );

    if (!showContainer) {
      return SizedBox.square(
        dimension: size,
        child: Center(child: glyph),
      );
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: colors.borderCard, width: 1),
      ),
      child: glyph,
    );
  }
}

class _EarWaveLogoPainter extends CustomPainter {
  const _EarWaveLogoPainter({
    required this.strokeColor,
    required this.waveColor,
    required this.focalDotColor,
  });

  final Color strokeColor;
  final Color waveColor;
  final Color focalDotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final double scale = s / 24.0;

    final Paint earPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint innerWavePaint = Paint()
      ..color = waveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35 * scale
      ..strokeCap = StrokeCap.round;

    // 1. 极简外耳廓（Helix -> Lobe 连续一笔黄金比例贝塞尔曲线）
    final Path outerEar = Path()
      ..moveTo(7.4 * scale, 8.6 * scale)
      ..cubicTo(
        7.4 * scale,
        4.3 * scale,
        13.2 * scale,
        3.1 * scale,
        16.2 * scale,
        5.8 * scale,
      )
      ..cubicTo(
        19.0 * scale,
        8.3 * scale,
        18.6 * scale,
        13.0 * scale,
        15.6 * scale,
        15.8 * scale,
      )
      ..cubicTo(
        13.8 * scale,
        17.5 * scale,
        13.5 * scale,
        20.2 * scale,
        10.7 * scale,
        20.4 * scale,
      )
      ..cubicTo(
        8.7 * scale,
        20.5 * scale,
        7.8 * scale,
        19.0 * scale,
        8.1 * scale,
        17.6 * scale,
      );
    canvas.drawPath(outerEar, earPaint);

    // 2. 内耳蜗弧线（Antihelix / Concha 轻柔内旋）
    final Path innerFold = Path()
      ..moveTo(10.6 * scale, 8.7 * scale)
      ..cubicTo(
        12.4 * scale,
        7.2 * scale,
        15.2 * scale,
        8.5 * scale,
        14.7 * scale,
        11.2 * scale,
      )
      ..cubicTo(
        14.3 * scale,
        13.0 * scale,
        12.4 * scale,
        13.6 * scale,
        11.4 * scale,
        14.8 * scale,
      );
    canvas.drawPath(innerFold, innerWavePaint);

    // 3. 左侧两道淡雅微声波涟漪（象征“聆听微语”）
    final Path rippleNear = Path()
      ..moveTo(5.2 * scale, 10.7 * scale)
      ..quadraticBezierTo(
        3.8 * scale,
        12.8 * scale,
        5.2 * scale,
        14.9 * scale,
      );
    canvas.drawPath(rippleNear, innerWavePaint);

    // 4. 耳道焦点处一颗柔和朱砂微点（呼应全局唯一高光色但极度克制）
    final Paint dotPaint = Paint()
      ..color = focalDotColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(11.1 * scale, 12.2 * scale),
      1.35 * scale,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _EarWaveLogoPainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor ||
        oldDelegate.waveColor != waveColor ||
        oldDelegate.focalDotColor != focalDotColor;
  }
}
