import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/model_manifest.dart';
import '../../providers/model_status_provider.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';
import '../widgets/voxtrace_logo.dart';

/// 页面 4：首次启动 / 本地无模型初始化引导页（1:1 复刻 #view-onboarding）
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoxTraceColors colors = context.vtColors;
    final ModelUiState state = ref.watch(modelStatusProvider);
    final ModelManifest pack = ModelManifest.defaultOfflinePack;
    final bool showProgress =
        state.isDownloading || state.percentage > 0 || state.errorMessage != null;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 44).clamp(0.0, 4000.0),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        // 顶部品牌图标牌
                        const Padding(
                          padding: EdgeInsets.only(bottom: 20),
                          child: VoxTraceLogoMark(size: 52, borderRadius: 15),
                        ),
                        Text(
                          '欢迎使用聆微',
                          style: VoxTraceTypography.sans(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                            height: 1.25,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '聆微语迹，留住每一句转瞬即逝的想法。开始前，请先将离线语音引擎下载到本机。',
                          style: VoxTraceTypography.sans(
                            fontSize: 13.5,
                            color: colors.textSecondary,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // 硬件铭牌风：模型规格说明卡片
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: colors.bgCard,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: colors.borderCard),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    '本地离线语音引擎',
                                    style: VoxTraceTypography.sans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                      height: 1.3,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.bgApp,
                                      borderRadius: BorderRadius.circular(999),
                                      border:
                                          Border.all(color: colors.borderCard),
                                    ),
                                    child: Text(
                                      pack.displaySizeBadge,
                                      style: VoxTraceTypography.mono(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _PledgeRow(
                                prefix: '仅需下载一次，完成后',
                                boldText: '永久断网可用',
                                colors: colors,
                              ),
                              const SizedBox(height: 10),
                              _PledgeRow(
                                prefix: '录音与文字全程留在本机，',
                                boldText: '0 云端上传',
                                colors: colors,
                              ),
                              const SizedBox(height: 10),
                              _PledgeRow(
                                prefix: '支持断点续传与 SHA-256 完整性校验',
                                boldText: '',
                                colors: colors,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        // 下载节点选择
                        Text(
                          '选择下载节点（免费直连）',
                          style: VoxTraceTypography.sans(
                            fontSize: 12,
                            color: colors.textTertiary,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: ModelMirrorSource.values
                              .map((ModelMirrorSource mirror) {
                            final bool active = state.selectedMirror == mirror;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: mirror == ModelMirrorSource.modelScope
                                      ? 8
                                      : 0,
                                ),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => ref
                                      .read(modelStatusProvider.notifier)
                                      .selectMirror(mirror),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? colors.bgCard
                                          : colors.bgApp,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: active
                                            ? colors.textPrimary
                                            : colors.borderCard,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          mirror.title,
                                          style: VoxTraceTypography.sans(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: active
                                                ? colors.textPrimary
                                                : colors.textSecondary,
                                            height: 1.3,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          mirror.subtitle,
                                          style: VoxTraceTypography.mono(
                                            fontSize: 10.5,
                                            color: colors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        // 下载进度展开面板
                        if (showProgress)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: colors.bgCard,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: colors.borderCard),
                            ),
                            child: Column(
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        state.statusText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VoxTraceTypography.sans(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: state.errorMessage != null
                                              ? colors.warnText
                                              : colors.textPrimary,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${state.percentage}%',
                                      style: VoxTraceTypography.mono(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: SizedBox(
                                    height: 4,
                                    child: LinearProgressIndicator(
                                      value: (state.percentage / 100.0)
                                          .clamp(0.0, 1.0),
                                      backgroundColor: colors.progressTrack,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        colors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      '${state.downloadedMB.toStringAsFixed(1)} / ${state.totalMB.toStringAsFixed(1)} MB',
                                      style: VoxTraceTypography.mono(
                                        fontSize: 11,
                                        color: colors.textTertiary,
                                      ),
                                    ),
                                    Text(
                                      state.isVerifying
                                          ? 'SHA-256 校验中'
                                          : (state.isDownloading
                                              ? '${state.speedMBps.toStringAsFixed(1)} MB/s'
                                              : '-- MB/s'),
                                      style: VoxTraceTypography.mono(
                                        fontSize: 11,
                                        color: colors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    // 底部双按钮操作区
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          SizedBox(
                            height: 50,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.btnContrastBg,
                                foregroundColor: colors.btnContrastText,
                                disabledBackgroundColor:
                                    colors.btnContrastBg.withValues(alpha: 0.6),
                                disabledForegroundColor: colors.btnContrastText,
                                shape: const StadiumBorder(),
                              ),
                              onPressed: state.isDownloading
                                  ? null
                                  : () => ref
                                      .read(modelStatusProvider.notifier)
                                      .startDownload(),
                              icon: const Icon(
                                Icons.download_rounded,
                                size: 18,
                              ),
                              label: Text(
                                state.isDownloading
                                    ? '正在下载至本机…'
                                    : (state.percentage > 0 &&
                                            !state.isModelReady
                                        ? '继续断点续传离线语音引擎'
                                        : '下载离线语音引擎（290MB）'),
                                style: VoxTraceTypography.sans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colors.btnContrastText,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 38,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: colors.textTertiary,
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () => ref
                                  .read(modelStatusProvider.notifier)
                                  .skipOnboardingForNow(),
                              child: Text(
                                '先逛逛，稍后下载',
                                style: VoxTraceTypography.sans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textTertiary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PledgeRow extends StatelessWidget {
  const _PledgeRow({
    required this.prefix,
    required this.boldText,
    required this.colors,
  });

  final String prefix;
  final String boldText;
  final VoxTraceColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(Icons.check_rounded, size: 16, color: colors.privacyText),
        const SizedBox(width: 9),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: prefix,
              style: VoxTraceTypography.sans(
                fontSize: 13,
                color: colors.textSecondary,
                height: 1.4,
              ),
              children: <InlineSpan>[
                if (boldText.isNotEmpty)
                  TextSpan(
                    text: boldText,
                    style: VoxTraceTypography.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      height: 1.4,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
