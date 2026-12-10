import 'package:flutter/material.dart';

/// 聆微 (VoxTrace) 排版与严格等宽数字规范
/// 所有计时器、时间戳、时长、网速、字数、版本号必须通过 [VoxTraceTypography.mono] 构造。
class VoxTraceTypography {
  const VoxTraceTypography._();

  static const List<String> sansFallback = <String>[
    'PingFang SC',
    'Noto Sans SC',
    'Microsoft YaHei',
    'sans-serif',
  ];

  static const List<String> monoFallback = <String>[
    'SFMono-Regular',
    'Menlo',
    'Consolas',
    'Liberation Mono',
    'monospace',
  ];

  /// 强制开启 tabularFigures 等宽数字样式（防止计时器/网速/字数跳动）
  static TextStyle mono({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w500,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: const <FontFeature>[
        FontFeature.tabularFigures(),
      ],
    );
  }

  /// 系统无衬线正文/标题样式
  static TextStyle sans({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w400,
    double height = 1.65,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamilyFallback: sansFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}
