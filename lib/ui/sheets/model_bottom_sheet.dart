import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/model_manifest.dart';
import '../../providers/model_status_provider.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 底部抽屉 1：离线语音引擎状态、SHA-256 校验与重新下载（复刻 #sheet-model）
class ModelBottomSheet extends ConsumerWidget {
  const ModelBottomSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoxTraceColors colors = context.vtColors;
    final ModelUiState modelState = ref.watch(modelStatusProvider);
    final int pct = modelState.isModelReady ? 100 : modelState.percentage;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Text(
                modelState.isModelReady
                    ? '本地离线语音引擎（已就绪）'
                    : '下载离线语音引擎（290MB）',
                style: VoxTraceTypography.sans(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.privacyBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                ModelManifest.defaultOfflinePack.quantizationBadge,
                style: VoxTraceTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.privacyText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '仅需下载一次。完成后永久断网免费，你的录音绝不会离开手机。',
          style: VoxTraceTypography.sans(
            fontSize: 13.5,
            color: colors.textSecondary,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 4,
                  child: LinearProgressIndicator(
                    value: (pct / 100.0).clamp(0.0, 1.0),
                    backgroundColor: colors.progressTrack,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      modelState.isDownloading
                          ? colors.accent
                          : colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 44,
              child: Text(
                '$pct%',
                textAlign: TextAlign.right,
                style: VoxTraceTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Text(
                modelState.statusText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VoxTraceTypography.sans(
                  fontSize: 12,
                  color: colors.textTertiary,
                  height: 1.4,
                ),
              ),
            ),
            if (modelState.isDownloading)
              Text(
                '${modelState.speedMBps.toStringAsFixed(1)} MB/s',
                style: VoxTraceTypography.mono(
                  fontSize: 11.5,
                  color: colors.textTertiary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.bgApp,
                    foregroundColor: colors.textPrimary,
                    side: BorderSide(color: colors.borderCard),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: modelState.isDownloading || modelState.isVerifying
                      ? null
                      : () {
                          if (modelState.isModelReady) {
                            ref
                                .read(modelStatusProvider.notifier)
                                .reverifyInstalledModel();
                          } else {
                            Navigator.of(context).pop();
                            ref
                                .read(modelStatusProvider.notifier)
                                .requireModelOrPromptOnboarding();
                          }
                        },
                  child: Text(
                    modelState.isModelReady ? '校验 SHA-256 完整性' : '去引导页下载',
                    style: VoxTraceTypography.sans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: colors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.btnContrastBg,
                    foregroundColor: colors.btnContrastText,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    '完成',
                    style: VoxTraceTypography.sans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.btnContrastText,
                      height: 1.2,
                    ),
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
