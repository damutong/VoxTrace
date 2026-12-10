import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/memo.dart';
import '../models/transcript_segment.dart';
import '../services/audio/audio_player_service.dart';
import '../services/share_export_service.dart';
import 'core_providers.dart';
import 'memo_list_provider.dart';

class DetailUiState {
  const DetailUiState({
    this.memo,
    this.isLoading = false,
    this.playback = const AudioPlaybackSnapshot(
      isPlaying: false,
      position: Duration.zero,
      duration: Duration.zero,
      speed: 1.0,
    ),
    this.activeSegmentIndex,
    this.copiedBannerActive = false,
  });

  final Memo? memo;
  final bool isLoading;
  final AudioPlaybackSnapshot playback;
  final int? activeSegmentIndex;
  final bool copiedBannerActive;

  DetailUiState copyWith({
    Memo? memo,
    bool? isLoading,
    AudioPlaybackSnapshot? playback,
    int? activeSegmentIndex,
    bool clearActiveSegment = false,
    bool? copiedBannerActive,
  }) {
    return DetailUiState(
      memo: memo ?? this.memo,
      isLoading: isLoading ?? this.isLoading,
      playback: playback ?? this.playback,
      activeSegmentIndex: clearActiveSegment
          ? null
          : (activeSegmentIndex ?? this.activeSegmentIndex),
      copiedBannerActive: copiedBannerActive ?? this.copiedBannerActive,
    );
  }
}

class DetailNotifier extends Notifier<DetailUiState> {
  AudioPlayerService? _playerService;
  StreamSubscription<AudioPlaybackSnapshot>? _playerSub;
  Timer? _titleDebounce;
  bool _titleDirty = false;
  final Map<int, Timer> _segmentDebounces = <int, Timer>{};
  Timer? _copyResetTimer;

  @override
  DetailUiState build() {
    ref.onDispose(() {
      _titleDebounce?.cancel();
      for (final Timer t in _segmentDebounces.values) {
        t.cancel();
      }
      _copyResetTimer?.cancel();
      _playerSub?.cancel();
      _playerService?.dispose();
    });
    return const DetailUiState();
  }

  Future<void> openMemo(String memoId) async {
    _titleDirty = false;
    state = const DetailUiState(isLoading: true);
    final Memo? loaded =
        await ref.read(memoRepositoryProvider).getMemoWithSegments(memoId);
    if (!ref.mounted) {
      return;
    }
    if (loaded == null) {
      state = const DetailUiState(isLoading: false);
      return;
    }

    _playerService ??= AudioPlayerService();
    await _playerSub?.cancel();
    _playerSub =
        _playerService!.snapshotStream.listen(_onPlaybackSnapshotChanged);

    await _playerService!.load(
      audioPath: loaded.audioPath,
      fallbackDurationSec: loaded.durationSec,
    );

    state = DetailUiState(
      memo: loaded,
      isLoading: false,
      playback: _playerService!.currentSnapshot,
    );
  }

  void _onPlaybackSnapshotChanged(AudioPlaybackSnapshot snap) {
    if (!ref.mounted) {
      return;
    }
    final Memo? memo = state.memo;
    int? matchedIdx = state.activeSegmentIndex;
    if (memo != null && memo.segments.isNotEmpty && snap.isPlaying) {
      final double posSec = snap.position.inMilliseconds / 1000.0;
      matchedIdx = _findSegmentIndexAtTime(memo.segments, posSec);
    }
    state = state.copyWith(
      playback: snap,
      activeSegmentIndex: matchedIdx,
    );
  }

  /// 二分查找当前播放秒数所属的段落索引
  int? _findSegmentIndexAtTime(List<TranscriptSegment> segments, double sec) {
    if (segments.isEmpty) {
      return null;
    }
    int low = 0;
    int high = segments.length - 1;
    int? candidate;
    while (low <= high) {
      final int mid = (low + high) >> 1;
      if (segments[mid].startSec <= sec + 0.15) {
        candidate = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return candidate ?? 0;
  }

  Future<void> togglePlayPause() async {
    await _playerService?.togglePlayPause();
  }

  Future<void> seekToFraction(double fraction) async {
    final int totalMs = state.playback.duration.inMilliseconds;
    if (totalMs <= 0) {
      return;
    }
    final int targetMs = (totalMs * fraction.clamp(0.0, 1.0)).round();
    await _playerService?.seek(Duration(milliseconds: targetMs));
  }

  Future<void> jumpToSegment(int index) async {
    final Memo? memo = state.memo;
    if (memo == null || index < 0 || index >= memo.segments.length) {
      return;
    }
    final TranscriptSegment seg = memo.segments[index];
    final Duration target =
        Duration(milliseconds: (seg.startSec * 1000).round());
    await _playerService?.seek(target);
    state = state.copyWith(activeSegmentIndex: index);
    ref.read(toastProvider.notifier).show(
          '已跳转至 ${VoxTraceFormatters.formatDuration(seg.startSec.round())}',
        );
  }

  Future<void> cyclePlaybackSpeed() async {
    final double? next = await _playerService?.cycleSpeed();
    if (next != null) {
      ref.read(toastProvider.notifier).show('播放速度 ${next.toStringAsFixed(1)}x');
    }
  }

  void updateTitleInline(String newTitle, {bool immediate = false}) {
    final Memo? memo = state.memo;
    if (memo == null || memo.title == newTitle) {
      return;
    }
    _titleDirty = true;
    state = state.copyWith(memo: memo.copyWith(title: newTitle));
    _titleDebounce?.cancel();
    if (immediate) {
      _persistTitle(memo.id, newTitle);
    } else {
      _titleDebounce = Timer(const Duration(milliseconds: 500), () {
        _persistTitle(memo.id, newTitle);
      });
    }
  }

  Future<void> _persistTitle(String memoId, String title) async {
    if (!ref.mounted || !_titleDirty) {
      return;
    }
    final String trimmed = title.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _titleDirty = false;
    await ref.read(memoRepositoryProvider).updateMemoTitle(memoId, trimmed);
    if (!ref.mounted) {
      return;
    }
    await ref.read(memoListProvider.notifier).refresh();
  }

  void updateSegmentTextInline(
    int index,
    String newText, {
    bool immediate = false,
  }) {
    final Memo? memo = state.memo;
    if (memo == null || index < 0 || index >= memo.segments.length) {
      return;
    }
    final List<TranscriptSegment> updated =
        List<TranscriptSegment>.from(memo.segments);
    final TranscriptSegment target = updated[index].copyWith(text: newText);
    updated[index] = target;
    state = state.copyWith(memo: memo.copyWith(segments: updated));

    final int? segId = target.id;
    if (segId == null) {
      return;
    }
    _segmentDebounces[segId]?.cancel();
    if (immediate) {
      _persistSegment(segId, newText);
    } else {
      _segmentDebounces[segId] = Timer(const Duration(milliseconds: 500), () {
        _persistSegment(segId, newText);
      });
    }
  }

  Future<void> _persistSegment(int segId, String text) async {
    if (!ref.mounted) {
      return;
    }
    await ref.read(memoRepositoryProvider).updateSegmentText(segId, text);
    if (!ref.mounted) {
      return;
    }
    await ref.read(memoListProvider.notifier).refresh();
  }

  Future<void> copyAllPlainText() async {
    final Memo? memo = state.memo;
    if (memo == null) {
      return;
    }
    final ShareExportService svc = ref.read(shareExportServiceProvider);
    final String plain = svc.formatMemoText(memo, ShareTextFormat.plain);
    await svc.copyToClipboard(plain);

    _copyResetTimer?.cancel();
    state = state.copyWith(copiedBannerActive: true);
    ref.read(toastProvider.notifier).show('全文已复制到剪贴板');
    _copyResetTimer = Timer(const Duration(milliseconds: 1800), () {
      state = state.copyWith(copiedBannerActive: false);
    });
  }

  Future<void> stopPlaybackOnExit() async {
    _titleDebounce?.cancel();
    final Memo? memo = state.memo;
    if (memo != null && _titleDirty) {
      await _persistTitle(memo.id, memo.title);
    }
    await _playerService?.stop();
  }
}

final NotifierProvider<DetailNotifier, DetailUiState> detailProvider =
    NotifierProvider<DetailNotifier, DetailUiState>(DetailNotifier.new);
