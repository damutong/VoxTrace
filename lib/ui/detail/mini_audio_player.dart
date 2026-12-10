import 'package:flutter/material.dart';

import '../../services/audio/audio_player_service.dart';
import '../../services/share_export_service.dart';
import '../../theme/voxtrace_colors.dart';
import '../../theme/voxtrace_typography.dart';

/// 结果页极简音频播放器（36px 播放钮 + 6px 可点击/拖拽朱砂红进度条 + 等宽时长 + 倍速胶囊）
class MiniAudioPlayer extends StatelessWidget {
  const MiniAudioPlayer({
    super.key,
    required this.snapshot,
    required this.onTogglePlay,
    required this.onSeekFraction,
    required this.onCycleSpeed,
  });

  final AudioPlaybackSnapshot snapshot;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onSeekFraction;
  final VoidCallback onCycleSpeed;

  void _handleGesturePosition(BoxConstraints constraints, Offset localPos) {
    if (constraints.maxWidth <= 0) {
      return;
    }
    final double fraction =
        (localPos.dx / constraints.maxWidth).clamp(0.0, 1.0);
    onSeekFraction(fraction);
  }

  @override
  Widget build(BuildContext context) {
    final VoxTraceColors colors = context.vtColors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: colors.bgCard,
        border: Border(
          bottom: BorderSide(color: colors.borderCard, width: 1),
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 36,
            height: 36,
            child: Material(
              color: colors.btnContrastBg,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTogglePlay,
                child: Icon(
                  snapshot.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 19,
                  color: colors.btnContrastText,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (TapDownDetails d) =>
                          _handleGesturePosition(constraints, d.localPosition),
                      onHorizontalDragUpdate: (DragUpdateDetails d) =>
                          _handleGesturePosition(constraints, d.localPosition),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            height: 6,
                            child: Stack(
                              children: <Widget>[
                                Container(color: colors.progressTrack),
                                FractionallySizedBox(
                                  widthFactor: snapshot.progress,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: colors.accent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      VoxTraceFormatters.formatDuration(
                        snapshot.position.inSeconds,
                      ),
                      style: VoxTraceTypography.mono(
                        fontSize: 10.5,
                        color: colors.textTertiary,
                      ),
                    ),
                    Text(
                      VoxTraceFormatters.formatDuration(
                        snapshot.duration.inSeconds,
                      ),
                      style: VoxTraceTypography.mono(
                        fontSize: 10.5,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onCycleSpeed,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: colors.bgApp,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.borderCard),
              ),
              child: Text(
                '${snapshot.speed.toStringAsFixed(1)}x',
                style: VoxTraceTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
