import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voxtrace/theme/voxtrace_colors.dart';
import 'package:voxtrace/theme/voxtrace_theme.dart';
import 'package:voxtrace/theme/voxtrace_typography.dart';

void main() {
  group('VoxTrace 视觉 Token 与等宽数字排版规范测试', () {
    test('浅色与深色主题严格注入 VoxTraceColors 且唯一高光色为朱砂红', () {
      final ThemeData light = VoxTraceTheme.light();
      final ThemeData dark = VoxTraceTheme.dark();

      final VoxTraceColors lightColors = light.extension<VoxTraceColors>()!;
      final VoxTraceColors darkColors = dark.extension<VoxTraceColors>()!;

      expect(lightColors.bgApp, const Color(0xFFF7F7F5));
      expect(lightColors.accent, const Color(0xFFE5484D));
      expect(darkColors.bgApp, const Color(0xFF111113));
      expect(darkColors.accent, const Color(0xFFFF5257));
      expect(light.cardTheme.elevation, 0);
      expect(dark.cardTheme.elevation, 0);
    });

    test('所有 mono 数字样式强制启用 FontFeature.tabularFigures()', () {
      final TextStyle timerStyle = VoxTraceTypography.mono(
        fontSize: 48,
        fontWeight: FontWeight.w300,
        color: Colors.black,
      );
      expect(
        timerStyle.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(timerStyle.fontFamily, 'monospace');
    });
  });
}
