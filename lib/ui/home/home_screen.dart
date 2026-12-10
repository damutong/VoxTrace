import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/memo.dart';
import '../../providers/memo_list_provider.dart';
import '../../providers/model_status_provider.dart';
import '../../providers/recording_provider.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';
import '../detail/detail_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../recording/recording_screen.dart';
import '../sheets/about_bottom_sheet.dart';
import '../sheets/model_bottom_sheet.dart';
import '../widgets/bottom_sheet_shell.dart';
import '../widgets/privacy_status_pill.dart';
import '../widgets/voxtrace_logo.dart';
import 'floating_dock.dart';
import 'memo_card.dart';

/// 页面 1：首页（顶栏引擎状态胶囊 + 最近转写卡片列表 + 毛玻璃悬浮坞，复刻 #view-home）
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _handleStartRecording(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ModelUiState modelState = ref.read(modelStatusProvider);
    if (!modelState.isModelReady) {
      ref.read(modelStatusProvider.notifier).requireModelOrPromptOnboarding();
      return;
    }

    final bool started =
        await ref.read(recordingProvider.notifier).startSession();
    if (!started || !context.mounted) {
      return;
    }

    final String? createdMemoId =
        await Navigator.of(context).push<String>(RecordingScreen.route());
    if (createdMemoId != null && context.mounted) {
      await Navigator.of(context)
          .push<void>(DetailScreen.route(memoId: createdMemoId));
    }
  }

  Future<void> _handleImportAudio(BuildContext context, WidgetRef ref) async {
    final ModelUiState modelState = ref.read(modelStatusProvider);
    if (!modelState.isModelReady) {
      ref.read(modelStatusProvider.notifier).requireModelOrPromptOnboarding();
      return;
    }

    final String? importedMemoId = await ref
        .read(memoListProvider.notifier)
        .importAndTranscribeAudio();
    if (importedMemoId != null && context.mounted) {
      await Navigator.of(context)
          .push<void>(DetailScreen.route(memoId: importedMemoId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoxTraceColors colors = context.vtColors;
    final ModelUiState modelState = ref.watch(modelStatusProvider);
    final MemoListState listState = ref.watch(memoListProvider);

    if (modelState.isInitialized && modelState.showOnboarding) {
      return const OnboardingScreen();
    }

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 顶部品牌与引擎状态栏
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      const VoxTraceLogoMark(size: 40, borderRadius: 12),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '聆微',
                              style: VoxTraceTypography.sans(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                                height: 1.25,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '聆微语迹，留住每一句转瞬即逝的想法',
                              style: VoxTraceTypography.sans(
                                fontSize: 11.5,
                                color: colors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: EdgeInsets.zero,
                        child: PrivacyStatusPill(
                          label: modelState.isModelReady
                              ? '本地引擎就绪'
                              : '未下载模型 · 去下载',
                          isWarning: !modelState.isModelReady,
                          onTap: () {
                            if (!modelState.isModelReady) {
                              ref
                                  .read(modelStatusProvider.notifier)
                                  .requireModelOrPromptOnboarding();
                            } else {
                              showVoxTraceBottomSheet<void>(
                                context: context,
                                builder: (_) => const ModelBottomSheet(),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                // 列表区
                Expanded(
                  child: listState.isLoading
                      ? Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.textTertiary,
                            ),
                          ),
                        )
                      : _buildMemoList(context, ref, listState.memos, colors),
                ),
              ],
            ),
            FloatingDock(
              isImporting: listState.isImporting,
              onImportTap: () => _handleImportAudio(context, ref),
              onRecordTap: () => _handleStartRecording(context, ref),
              onAboutTap: () {
                showVoxTraceBottomSheet<void>(
                  context: context,
                  builder: (_) => const AboutBottomSheet(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemoList(
    BuildContext context,
    WidgetRef ref,
    List<Memo> memos,
    VoxTraceColors colors,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 132),
      itemCount: memos.isEmpty ? 2 : memos.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  '最近转写',
                  style: VoxTraceTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                    height: 1.3,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  '${memos.length} 条记录',
                  style: VoxTraceTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          );
        }

        if (memos.isEmpty) {
          return Container(
            margin: const EdgeInsets.only(top: 28),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
            decoration: BoxDecoration(
              color: colors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.borderCard),
            ),
            child: Column(
              children: <Widget>[
                Icon(
                  Icons.graphic_eq_rounded,
                  size: 32,
                  color: colors.textTertiary,
                ),
                const SizedBox(height: 12),
                Text(
                  '尚无本地转写记录',
                  style: VoxTraceTypography.sans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '点击下方朱砂红按钮开始离线录音，或导入手机本地音频文件',
                  textAlign: TextAlign.center,
                  style: VoxTraceTypography.sans(
                    fontSize: 12.5,
                    color: colors.textSecondary,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          );
        }

        final Memo memo = memos[index - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MemoCard(
            memo: memo,
            onTap: () {
              Navigator.of(context)
                  .push<void>(DetailScreen.route(memoId: memo.id));
            },
            onConfirmDelete: () =>
                ref.read(memoListProvider.notifier).deleteMemo(memo.id),
          ),
        );
      },
    );
  }
}
