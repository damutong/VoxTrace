import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'voxtrace_colors.dart';
import 'voxtrace_typography.dart';

/// 聆微 (VoxTrace) 浅色/深色 ThemeData 构建器
/// 拒绝系统默认 Material 蓝紫配色与厚重阴影。
class VoxTraceTheme {
  const VoxTraceTheme._();

  static ThemeData light() => _build(
        brightness: Brightness.light,
        colors: VoxTraceColors.light,
        overlayStyle: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: VoxTraceColors.light.bgApp,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        colors: VoxTraceColors.dark,
        overlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: VoxTraceColors.dark.bgApp,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      );

  static ThemeData _build({
    required Brightness brightness,
    required VoxTraceColors colors,
    required SystemUiOverlayStyle overlayStyle,
  }) {
    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: Colors.white,
      secondary: colors.btnContrastBg,
      onSecondary: colors.btnContrastText,
      error: colors.accent,
      onError: Colors.white,
      surface: colors.bgCard,
      onSurface: colors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.bgApp,
      canvasColor: colors.bgCard,
      dividerColor: colors.borderCard,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.bgApp,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: overlayStyle,
      ),
      cardTheme: CardThemeData(
        color: colors.bgCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.borderCard, width: 1),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accent,
        selectionColor: colors.accent.withValues(alpha: 0.18),
        selectionHandleColor: colors.accent,
      ),
      textTheme: TextTheme(
        headlineMedium: VoxTraceTypography.sans(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
          height: 1.25,
          letterSpacing: -0.4,
        ),
        titleMedium: VoxTraceTypography.sans(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
          height: 1.4,
        ),
        bodyLarge: VoxTraceTypography.sans(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: colors.textPrimary,
          height: 1.7,
        ),
        bodyMedium: VoxTraceTypography.sans(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: colors.textSecondary,
          height: 1.6,
        ),
        bodySmall: VoxTraceTypography.sans(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: colors.textTertiary,
          height: 1.4,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        colors,
      ],
    );
  }
}
