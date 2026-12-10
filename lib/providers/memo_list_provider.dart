import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/memo_repository.dart';
import '../models/memo.dart';
import '../models/transcript_segment.dart';
import '../services/asr/asr_engine.dart';
import 'core_providers.dart';

class MemoListState {
  const MemoListState({
    this.memos = const <Memo>[],
    this.isLoading = true,
    this.isImporting = false,
  });

  final List<Memo> memos;
  final bool isLoading;
  final bool isImporting;

  MemoListState copyWith({
    List<Memo>? memos,
    bool? isLoading,
    bool? isImporting,
  }) {
    return MemoListState(
      memos: memos ?? this.memos,
      isLoading: isLoading ?? this.isLoading,
      isImporting: isImporting ?? this.isImporting,
    );
  }
}

class MemoListNotifier extends Notifier<MemoListState> {
  Future<void>? _bootstrapFuture;

  @override
  MemoListState build() {
    Future<void>.microtask(ensureLoaded);
    return const MemoListState(isLoading: true);
  }

  Future<void> ensureLoaded() {
    return _bootstrapFuture ??= _bootstrapAndLoad();
  }

  Future<void> _bootstrapAndLoad() async {
    final MemoRepository repo = ref.read(memoRepositoryProvider);
    await repo.recoverInterruptedMemos();
    await repo.seedDemoMemosIfFirstRun();
    await refresh();
  }

  Future<void> refresh() async {
    if (!ref.mounted) {
      return;
    }
    final List<Memo> list = await ref.read(memoRepositoryProvider).listMemos();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(memos: list, isLoading: false);
  }

  Future<void> deleteMemo(String memoId) async {
    await ref.read(memoRepositoryProvider).deleteMemo(memoId);
    await refresh();
    ref.read(toastProvider.notifier).show('已从本机删除该条记录');
  }

  /// 选择本地音频文件（.m4a / .mp3 / .wav / .aac）并在本机离线批量转写
  Future<String?> importAndTranscribeAudio() async {
    if (state.isImporting) {
      return null;
    }

    final FilePickerResult? picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['m4a', 'mp3', 'wav', 'aac'],
    );
    if (picked == null || picked.files.isEmpty) {
      return null;
    }

    final String? srcPath = picked.files.single.path;
    if (srcPath == null || srcPath.isEmpty) {
      ref.read(toastProvider.notifier).show('无法读取所选音频文件路径');
      return null;
    }

    state = state.copyWith(isImporting: true);
    final MemoRepository repo = ref.read(memoRepositoryProvider);
    final AsrEngine engine = ref.read(asrEngineProvider);

    final String memoId = _newMemoId('imp');
    final String rawName = p.basenameWithoutExtension(srcPath).trim();
    final String title = rawName.isEmpty ? '导入音频转写' : rawName;
    final String ext = p.extension(srcPath).toLowerCase();

    try {
      final Directory docDir = await getApplicationDocumentsDirectory();
      final Directory recDir = Directory(p.join(docDir.path, 'recordings'));
      await recDir.create(recursive: true);

      final String savedAudioPath = p.join(recDir.path, '$memoId$ext');
      await File(srcPath).copy(savedAudioPath);

      final Memo pending = Memo(
        id: memoId,
        title: title,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        durationSec: 0,
        audioPath: savedAudioPath,
        sourceType: MemoSourceType.importAudio,
        status: MemoStatus.transcribing,
      );
      await repo.createPendingMemo(pending);
      await refresh();
      ref.read(toastProvider.notifier).show('正在本机离线转写导入音频…');

      final List<TranscriptSegment> rawSegments =
          await engine.transcribeFile(savedAudioPath);
      final List<TranscriptSegment> finalSegments = rawSegments.isNotEmpty
          ? rawSegments
              .asMap()
              .entries
              .map(
                (MapEntry<int, TranscriptSegment> e) => e.value.copyWith(
                  memoId: memoId,
                  sortOrder: e.key,
                ),
              )
              .toList()
          : <TranscriptSegment>[
              TranscriptSegment(
                memoId: memoId,
                startSec: 0,
                text: '（未检测到清晰语音段落，可在此点击手动补充纪要）',
                sortOrder: 0,
              ),
            ];

      final int estimatedDuration = finalSegments.isNotEmpty
          ? (finalSegments.last.startSec.round() + 8).clamp(5, 86400)
          : 5;

      await repo.saveMemoWithSegments(
        pending.copyWith(
          durationSec: estimatedDuration,
          status: MemoStatus.done,
          segments: finalSegments,
        ),
      );
      state = state.copyWith(isImporting: false);
      await refresh();
      ref.read(toastProvider.notifier).show('导入音频离线转写完成');
      return memoId;
    } catch (e) {
      await repo.updateMemoStatusAndDuration(
        memoId: memoId,
        status: MemoStatus.failed,
        durationSec: 0,
      );
      state = state.copyWith(isImporting: false);
      await refresh();
      ref.read(toastProvider.notifier).show('音频离线转写失败: $e');
      return null;
    }
  }

  static String _newMemoId(String prefix) {
    final int ts = DateTime.now().millisecondsSinceEpoch;
    final int rnd = Random.secure().nextInt(0xFFFFFF);
    return '${prefix}_${ts}_${rnd.toRadixString(16).padLeft(6, '0')}';
  }
}

final NotifierProvider<MemoListNotifier, MemoListState> memoListProvider =
    NotifierProvider<MemoListNotifier, MemoListState>(MemoListNotifier.new);
