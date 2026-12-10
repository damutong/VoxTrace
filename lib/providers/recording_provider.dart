import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/memo_repository.dart';
import '../models/memo.dart';
import '../models/transcript_segment.dart';
import '../services/asr/asr_engine.dart';
import '../services/audio/amplitude_meter.dart';
import '../services/audio/pcm_wav_tee_recorder.dart';
import '../services/foreground_task_service.dart';
import 'core_providers.dart';
import 'memo_list_provider.dart';

class RecordingSessionState {
  const RecordingSessionState({
    this.isActive = false,
    this.isPaused = false,
    this.isFinishing = false,
    this.isWakelockEnabled = false,
    this.elapsedSec = 0,
    this.waveformHeights = const <double>[],
    this.liveSegments = const <TranscriptSegment>[],
    this.activeMemoId,
    this.audioFilePath,
  });

  factory RecordingSessionState.idle() => RecordingSessionState(
        waveformHeights: AmplitudeMeter.idleBars(),
      );

  final bool isActive;
  final bool isPaused;
  final bool isFinishing;
  final bool isWakelockEnabled;
  final int elapsedSec;
  final List<double> waveformHeights;
  final List<TranscriptSegment> liveSegments;
  final String? activeMemoId;
  final String? audioFilePath;

  RecordingSessionState copyWith({
    bool? isActive,
    bool? isPaused,
    bool? isFinishing,
    bool? isWakelockEnabled,
    int? elapsedSec,
    List<double>? waveformHeights,
    List<TranscriptSegment>? liveSegments,
    String? activeMemoId,
    String? audioFilePath,
  }) {
    return RecordingSessionState(
      isActive: isActive ?? this.isActive,
      isPaused: isPaused ?? this.isPaused,
      isFinishing: isFinishing ?? this.isFinishing,
      isWakelockEnabled: isWakelockEnabled ?? this.isWakelockEnabled,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      waveformHeights: waveformHeights ?? this.waveformHeights,
      liveSegments: liveSegments ?? this.liveSegments,
      activeMemoId: activeMemoId ?? this.activeMemoId,
      audioFilePath: audioFilePath ?? this.audioFilePath,
    );
  }
}

class RecordingNotifier extends Notifier<RecordingSessionState> {
  PcmWavTeeRecorder? _recorder;
  Timer? _clockTimer;
  StreamSubscription<List<double>>? _waveSub;
  StreamSubscription<TranscriptSegment>? _asrSub;

  @override
  RecordingSessionState build() {
    ref.onDispose(_cleanupSync);
    return RecordingSessionState.idle();
  }

  void _cleanupSync() {
    _clockTimer?.cancel();
    _waveSub?.cancel();
    _asrSub?.cancel();
    _recorder?.dispose();
  }

  /// 开启前台保活服务 + 麦克风 16kHz PCM 录制 + 离线流式识别
  Future<bool> startSession() async {
    if (state.isActive) {
      return true;
    }

    final ForegroundTaskService fgService =
        ref.read(foregroundTaskServiceProvider);
    _recorder ??= PcmWavTeeRecorder();
    if (!(await _recorder!.hasPermission())) {
      ref.read(toastProvider.notifier).show('需要麦克风录音权限才能进行本地离线录音');
      return false;
    }
    await fgService.requestNotificationPermissionIfNeeded();

    final Directory docDir = await getApplicationDocumentsDirectory();
    final Directory recDir = Directory(p.join(docDir.path, 'recordings'));
    await recDir.create(recursive: true);

    final DateTime now = DateTime.now();
    final String hm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final String memoId =
        'rec_${now.millisecondsSinceEpoch}_${Random.secure().nextInt(0xFFFF).toRadixString(16)}';
    final String wavPath = p.join(recDir.path, '$memoId.wav');

    final Memo pendingMemo = Memo(
      id: memoId,
      title: '离线会议记录 $hm',
      createdAtMs: now.millisecondsSinceEpoch,
      durationSec: 0,
      audioPath: wavPath,
      sourceType: MemoSourceType.record,
      status: MemoStatus.transcribing,
    );

    final MemoRepository repo = ref.read(memoRepositoryProvider);
    await repo.createPendingMemo(pendingMemo);

    try {
      await fgService.startRecordingForegroundService();
      await _recorder!.start(outputWavPath: wavPath);
    } catch (e) {
      await repo.deleteMemo(memoId);
      await fgService.stopAll();
      ref.read(toastProvider.notifier).show('无法启动麦克风采集: $e');
      return false;
    }

    state = RecordingSessionState(
      isActive: true,
      isPaused: false,
      isFinishing: false,
      isWakelockEnabled: false,
      elapsedSec: 0,
      waveformHeights: AmplitudeMeter.idleBars(),
      liveSegments: const <TranscriptSegment>[],
      activeMemoId: memoId,
      audioFilePath: wavPath,
    );

    _waveSub = _recorder!.waveformStream?.listen((List<double> bars) {
      if (state.isActive && !state.isPaused) {
        state = state.copyWith(waveformHeights: bars);
      }
    });

    final AsrEngine engine = ref.read(asrEngineProvider);
    final Stream<List<int>>? pcmStream = _recorder!.pcmStream;
    if (pcmStream != null) {
      _asrSub = engine
          .transcribeSegmentStream(pcmStream, memoId: memoId)
          .listen((TranscriptSegment seg) async {
        final TranscriptSegment saved = await repo.appendSegment(seg);
        if (state.activeMemoId == memoId) {
          state = state.copyWith(
            liveSegments: <TranscriptSegment>[...state.liveSegments, saved],
          );
        }
      });
    }

    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!state.isActive || state.isPaused) {
        return;
      }
      final int nextSec = state.elapsedSec + 1;
      state = state.copyWith(elapsedSec: nextSec);
      if (nextSec % 5 == 0) {
        fgService.updateNotificationTimer(
          elapsedSeconds: nextSec,
          isPaused: false,
        );
      }
    });

    return true;
  }

  Future<void> togglePause() async {
    if (!state.isActive || state.isFinishing) {
      return;
    }
    final ForegroundTaskService fgService =
        ref.read(foregroundTaskServiceProvider);
    if (state.isPaused) {
      await _recorder?.resume();
      state = state.copyWith(isPaused: false);
      await fgService.updateNotificationTimer(
        elapsedSeconds: state.elapsedSec,
        isPaused: false,
      );
    } else {
      await _recorder?.pause();
      state = state.copyWith(
        isPaused: true,
        waveformHeights: AmplitudeMeter.pausedBars(),
      );
      await fgService.updateNotificationTimer(
        elapsedSeconds: state.elapsedSec,
        isPaused: true,
      );
    }
  }

  Future<void> toggleWakelock() async {
    final bool next = !state.isWakelockEnabled;
    await ref.read(foregroundTaskServiceProvider).setWakelock(next);
    state = state.copyWith(isWakelockEnabled: next);
    ref
        .read(toastProvider.notifier)
        .show(next ? '已开启录音屏幕常亮防息屏' : '已关闭屏幕常亮（锁屏仍后台保活录音）');
  }

  /// 结束录音、冲刷尾部语音缓冲、停止前台保活服务并返回生成的 Memo ID
  Future<String?> finishAndSaveSession() async {
    if (!state.isActive || state.isFinishing) {
      return null;
    }
    final String? memoId = state.activeMemoId;
    final String? wavPath = state.audioFilePath;
    state = state.copyWith(isFinishing: true);

    _clockTimer?.cancel();
    _clockTimer = null;
    await _waveSub?.cancel();
    _waveSub = null;

    int wavDurationSec = 0;
    try {
      wavDurationSec = await (_recorder?.stop() ?? Future<int>.value(0));
      // 等待 ASR Isolate 将最后一句 flush 落库
      await _asrSub?.asFuture<void>().timeout(
            const Duration(seconds: 4),
            onTimeout: () {},
          );
    } catch (_) {
    } finally {
      await _asrSub?.cancel();
      _asrSub = null;
      await ref.read(foregroundTaskServiceProvider).stopAll();
    }

    if (memoId == null) {
      state = RecordingSessionState.idle();
      return null;
    }

    final MemoRepository repo = ref.read(memoRepositoryProvider);
    final int finalDuration =
        max(1, wavDurationSec > 0 ? wavDurationSec : state.elapsedSec);

    // 若流式阶段未吐出任何段落但音频有效，尝试整段兜底离线识别一次
    Memo? current = await repo.getMemoWithSegments(memoId);
    if ((current?.segments.isEmpty ?? true) &&
        wavPath != null &&
        File(wavPath).existsSync()) {
      try {
        final List<TranscriptSegment> fallback =
            await ref.read(asrEngineProvider).transcribeFile(wavPath);
        for (int i = 0; i < fallback.length; i++) {
          await repo.appendSegment(
            fallback[i].copyWith(memoId: memoId, sortOrder: i),
          );
        }
      } catch (_) {}
      current = await repo.getMemoWithSegments(memoId);
    }

    if (current != null && current.segments.isEmpty) {
      await repo.appendSegment(
        TranscriptSegment(
          memoId: memoId,
          startSec: 0,
          text: '（未检测到人声内容，点击此处可直接补充文字笔记）',
          sortOrder: 0,
        ),
      );
    }

    await repo.updateMemoStatusAndDuration(
      memoId: memoId,
      status: MemoStatus.done,
      durationSec: finalDuration,
    );

    state = RecordingSessionState.idle();
    await ref.read(memoListProvider.notifier).refresh();
    ref.read(toastProvider.notifier).show('离线转写已完成并保存');
    return memoId;
  }
}

final NotifierProvider<RecordingNotifier, RecordingSessionState>
    recordingProvider =
    NotifierProvider<RecordingNotifier, RecordingSessionState>(
  RecordingNotifier.new,
);
