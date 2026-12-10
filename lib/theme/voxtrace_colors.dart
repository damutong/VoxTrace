import 'package:flutter/material.dart';

/// 聆微 (VoxTrace) 视觉设计系统色彩 Tokens
/// 1:1 映射 specs/voxtrace_ui.html (:root 与 [data-theme="dark"])
@immutable
class VoxTraceColors extends ThemeExtension<VoxTraceColors> {
  const VoxTraceColors({
    required this.bgApp,
    required this.bgCard,
    required this.borderCard,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentHover,
    required this.privacyText,
    required this.privacyBg,
    required this.warnText,
    required this.warnBg,
    required this.dockBg,
    required this.dockBorder,
    required this.btnContrastBg,
    required this.btnContrastText,
    required this.btnMutedBg,
    required this.btnMutedText,
    required this.progressTrack,
    required this.sheetBackdrop,
    required this.highlightBg,
  });

  final Color bgApp;
  final Color bgCard;
  final Color borderCard;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentHover;
  final Color privacyText;
  final Color privacyBg;
  final Color warnText;
  final Color warnBg;
  final Color dockBg;
  final Color dockBorder;
  final Color btnContrastBg;
  final Color btnContrastText;
  final Color btnMutedBg;
  final Color btnMutedText;
  final Color progressTrack;
  final Color sheetBackdrop;
  final Color highlightBg;

  /// 浅色模式（默认 · Braun 暖纸白极简）
  static const VoxTraceColors light = VoxTraceColors(
    bgApp: Color(0xFFF7F7F5),
    bgCard: Color(0xFFFFFFFF),
    borderCard: Color(0xFFEAEAE6),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF71717A),
    textTertiary: Color(0xFFA1A1AA),
    accent: Color(0xFFE5484D),
    accentHover: Color(0xFFD13B40),
    privacyText: Color(0xFF10B981),
    privacyBg: Color(0xFFECFDF5),
    warnText: Color(0xFFD97706),
    warnBg: Color.fromRGBO(245, 158, 11, 0.14),
    dockBg: Color.fromRGBO(255, 255, 255, 0.82),
    dockBorder: Color.fromRGBO(234, 234, 230, 0.90),
    btnContrastBg: Color(0xFF18181B),
    btnContrastText: Color(0xFFFFFFFF),
    btnMutedBg: Color(0xFFECECE8),
    btnMutedText: Color(0xFF18181B),
    progressTrack: Color(0xFFE5E5E0),
    sheetBackdrop: Color.fromRGBO(24, 24, 27, 0.35),
    highlightBg: Color.fromRGBO(229, 72, 77, 0.06),
  );

  /// 深色模式（深炭黑工业风）
  static const VoxTraceColors dark = VoxTraceColors(
    bgApp: Color(0xFF111113),
    bgCard: Color(0xFF1C1C1F),
    borderCard: Color(0xFF2A2A2E),
    textPrimary: Color(0xFFF4F4F5),
    textSecondary: Color(0xFFA1A1AA),
    textTertiary: Color(0xFF63636B),
    accent: Color(0xFFFF5257),
    accentHover: Color(0xFFFF6B70),
    privacyText: Color(0xFF34D399),
    privacyBg: Color.fromRGBO(52, 211, 153, 0.15),
    warnText: Color(0xFFFBBF24),
    warnBg: Color.fromRGBO(245, 158, 11, 0.18),
    dockBg: Color.fromRGBO(28, 28, 31, 0.82),
    dockBorder: Color.fromRGBO(42, 42, 46, 0.90),
    btnContrastBg: Color(0xFFF4F4F5),
    btnContrastText: Color(0xFF111113),
    btnMutedBg: Color(0xFF27272B),
    btnMutedText: Color(0xFFF4F4F5),
    progressTrack: Color(0xFF2E2E33),
    sheetBackdrop: Color.fromRGBO(0, 0, 0, 0.60),
    highlightBg: Color.fromRGBO(255, 82, 87, 0.10),
  );

  @override
  VoxTraceColors copyWith({
    Color? bgApp,
    Color? bgCard,
    Color? borderCard,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? accent,
    Color? accentHover,
    Color? privacyText,
    Color? privacyBg,
    Color? warnText,
    Color? warnBg,
    Color? dockBg,
    Color? dockBorder,
    Color? btnContrastBg,
    Color? btnContrastText,
    Color? btnMutedBg,
    Color? btnMutedText,
    Color? progressTrack,
    Color? sheetBackdrop,
    Color? highlightBg,
  }) {
    return VoxTraceColors(
      bgApp: bgApp ?? this.bgApp,
      bgCard: bgCard ?? this.bgCard,
      borderCard: borderCard ?? this.borderCard,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      privacyText: privacyText ?? this.privacyText,
      privacyBg: privacyBg ?? this.privacyBg,
      warnText: warnText ?? this.warnText,
      warnBg: warnBg ?? this.warnBg,
      dockBg: dockBg ?? this.dockBg,
      dockBorder: dockBorder ?? this.dockBorder,
      btnContrastBg: btnContrastBg ?? this.btnContrastBg,
      btnContrastText: btnContrastText ?? this.btnContrastText,
      btnMutedBg: btnMutedBg ?? this.btnMutedBg,
      btnMutedText: btnMutedText ?? this.btnMutedText,
      progressTrack: progressTrack ?? this.progressTrack,
      sheetBackdrop: sheetBackdrop ?? this.sheetBackdrop,
      highlightBg: highlightBg ?? this.highlightBg,
    );
  }

  @override
  VoxTraceColors lerp(ThemeExtension<VoxTraceColors>? other, double t) {
    if (other is! VoxTraceColors) {
      return this;
    }
    return VoxTraceColors(
      bgApp: Color.lerp(bgApp, other.bgApp, t)!,
      bgCard: Color.lerp(bgCard, other.bgCard, t)!,
      borderCard: Color.lerp(borderCard, other.borderCard, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentHover: Color.lerp(accentHover, other.accentHover, t)!,
      privacyText: Color.lerp(privacyText, other.privacyText, t)!,
      privacyBg: Color.lerp(privacyBg, other.privacyBg, t)!,
      warnText: Color.lerp(warnText, other.warnText, t)!,
      warnBg: Color.lerp(warnBg, other.warnBg, t)!,
      dockBg: Color.lerp(dockBg, other.dockBg, t)!,
      dockBorder: Color.lerp(dockBorder, other.dockBorder, t)!,
      btnContrastBg: Color.lerp(btnContrastBg, other.btnContrastBg, t)!,
      btnContrastText: Color.lerp(btnContrastText, other.btnContrastText, t)!,
      btnMutedBg: Color.lerp(btnMutedBg, other.btnMutedBg, t)!,
      btnMutedText: Color.lerp(btnMutedText, other.btnMutedText, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
      sheetBackdrop: Color.lerp(sheetBackdrop, other.sheetBackdrop, t)!,
      highlightBg: Color.lerp(highlightBg, other.highlightBg, t)!,
    );
  }
}

extension VoxTraceColorsContext on BuildContext {
  VoxTraceColors get vtColors =>
      Theme.of(this).extension<VoxTraceColors>() ?? VoxTraceColors.light;
}
