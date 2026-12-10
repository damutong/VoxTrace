import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/core_providers.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';
import '../widgets/privacy_status_pill.dart';
import '../widgets/voxtrace_logo.dart';

/// 底部抽屉 2：关于与工具箱（开源透明 + 外观浅深切换 + 私域承接，复刻 #sheet-about）
class AboutBottomSheet extends ConsumerWidget {
  const AboutBottomSheet({super.key});

  static const String repoUrl = 'github.com/damutong/VoxTrace';
  static const String wechatAccountName = '聆微离线AI工具箱';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoxTraceColors colors = context.vtColors;
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final bool isDark = themeMode == ThemeMode.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const VoxTraceLogoMark(size: 46, borderRadius: 13),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '聆微 · VoxTrace',
                    style: VoxTraceTypography.sans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '聆微语迹，留住每一句转瞬即逝的想法',
                    style: VoxTraceTypography.sans(
                      fontSize: 12,
                      color: colors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'v1.0.0-mvp · MIT Open Source',
                    style: VoxTraceTypography.mono(
                      fontSize: 11,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const PrivacyStatusPill(label: '0 联网权限'),
          ],
        ),
        const SizedBox(height: 14),
        // 外观模式快速切换栏（浅色暖纸白 / 深色深炭黑）
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => ref.read(themeModeProvider.notifier).toggleLightDark(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: colors.bgApp,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.borderCard),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      isDark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      size: 16,
                      color: colors.textPrimary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isDark ? '深炭黑工业模式' : '暖纸白极简模式（默认）',
                      style: VoxTraceTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
                Text(
                  '点击切换',
                  style: VoxTraceTypography.sans(
                    fontSize: 12,
                    color: colors.textTertiary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // 开源透明卡片
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            await ref.read(shareExportServiceProvider).copyToClipboard(repoUrl);
            ref.read(toastProvider.notifier).show('开源仓库地址已复制');
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.bgApp,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.borderCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '源代码完全公开，可自行审查与编译',
                  style: VoxTraceTypography.sans(
                    fontSize: 12,
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  repoUrl,
                  style: VoxTraceTypography.mono(
                    fontSize: 12,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // 维护者与私域引导
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.bgApp,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.borderCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '由创作者开源维护 · 免费离线 AI 工具箱',
                style: VoxTraceTypography.sans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '如果你觉得好用，欢迎关注公众号获取更多免费离线 AI 效率小工具，或在交流群里反馈 Bug 与新需求。',
                style: VoxTraceTypography.sans(
                  fontSize: 12.5,
                  color: colors.textSecondary,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.btnContrastBg,
                    foregroundColor: colors.btnContrastText,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () async {
                    await ref
                        .read(shareExportServiceProvider)
                        .copyToClipboard(wechatAccountName);
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                    ref
                        .read(toastProvider.notifier)
                        .show('公众号「$wechatAccountName」已复制');
                  },
                  child: Text(
                    '复制公众号名称',
                    style: VoxTraceTypography.sans(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.btnContrastText,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 84,
              height: 46,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: colors.bgApp,
                  foregroundColor: colors.textSecondary,
                  side: BorderSide(color: colors.borderCard),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  '关闭',
                  style: VoxTraceTypography.sans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
