import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/recording_provider.dart';
import '../../services/share_export_service.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';
import '../widgets/privacy_status_pill.dart';
import 'live_transcript_view.dart';
import 'waveform_bars.dart';

/// 页面 2：录音专注页（从底部平滑向上滑入全屏，复刻 #view-recording）
class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key});

  static Route<String> route() {
    return PageRouteBuilder<String>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => const RecordingScreen(),
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        final CurvedAnimation curved = CurvedAnimation(
          parent: animation,
          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.42,
      upperBound: 1.0,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _handleFinish() async {
    final String? memoId =
        await ref.read(recordingProvider.notifier).finishAndSaveSession();
    if (mounted) {
      Navigator.of(context).pop<String>(memoId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;
    final RecordingSessionState recState = ref.watch(recordingProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) async {
        if (!didPop && !recState.isFinishing) {
          await _handleFinish();
        }
      },
      child: Scaffold(
        backgroundColor: colors.bgApp,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              // 顶部栏：居中隐私锁屏不断录胶囊 + 右侧防息屏开关
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const SizedBox(width: 36, height: 36),
                    const PrivacyStatusPill(
                      label: '离线处理中 · 锁屏不断录',
                      showLockIcon: true,
                    ),
                    GestureDetector(
                      onTap: () =>
                          ref.read(recordingProvider.notifier).toggleWakelock(),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: recState.isWakelockEnabled
                              ? colors.accent.withValues(alpha: 0.12)
                              : colors.bgCard,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: recState.isWakelockEnabled
                                ? colors.accent
                                : colors.borderCard,
                          ),
                        ),
                        child: Icon(
                          Icons.wb_sunny_outlined,
                          size: 17,
                          color: recState.isWakelockEnabled
                              ? colors.accent
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 中部视觉核心
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    // 呼吸红点 + 状态文案
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        FadeTransition(
                          opacity: recState.isPaused
                              ? const AlwaysStoppedAnimation<double>(0.35)
                              : _pulseController,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          recState.isFinishing
                              ? '正在封存本地音频与纪要…'
                              : (recState.isPaused
                                  ? '已暂停录音'
                                  : '正在本地实时转写'),
                          style: VoxTraceTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // 48px 超大号等宽计时器
                    Text(
                      VoxTraceFormatters.formatTimer(recState.elapsedSec),
                      style: VoxTraceTypography.mono(
                        fontSize: 48,
                        fontWeight: FontWeight.w300,
                        color: colors.textPrimary,
                        height: 1.15,
                        letterSpacing: -1.0,
                      ),
                    ),
                    const SizedBox(height: 28),
                    // 30 根实时声波条
                    WaveformBars(
                      heights: recState.waveformHeights,
                      isPaused: recState.isPaused,
                    ),
                    const SizedBox(height: 24),
                    // 上下渐隐实时字幕区
                    LiveTranscriptView(segments: recState.liveSegments),
                  ],
                ),
              ),
              // 底部控制栏：左侧 56px 暂停/继续圆钮 + 右侧高对比胶囊「完成并转写」
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: Material(
                        color: colors.btnMutedBg,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: recState.isFinishing
                              ? null
                              : () => ref
                                  .read(recordingProvider.notifier)
                                  .togglePause(),
                          child: Icon(
                            recState.isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 26,
                            color: colors.btnMutedText,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.btnContrastBg,
                            foregroundColor: colors.btnContrastText,
                            shape: const StadiumBorder(),
                          ),
                          onPressed:
                              recState.isFinishing ? null : _handleFinish,
                          icon: Icon(
                            Icons.stop_rounded,
                            size: 20,
                            color: colors.btnContrastText,
                          ),
                          label: Text(
                            recState.isFinishing ? '正在保存…' : '完成并转写',
                            style: VoxTraceTypography.sans(
                              fontSize: 15,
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
