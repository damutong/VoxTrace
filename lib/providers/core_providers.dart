import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database_helper.dart';
import '../data/memo_repository.dart';
import '../data/model_downloader.dart';
import '../services/asr/asr_engine.dart';
import '../services/asr/mock_asr_engine.dart';
import '../services/asr/sherpa_asr_engine.dart';
import '../services/audio/native_audio_decoder.dart';
import '../services/foreground_task_service.dart';
import '../services/share_export_service.dart';

const bool kUseMockAsrEnv =
    bool.fromEnvironment('USE_MOCK_ASR', defaultValue: false);

final Provider<DatabaseHelper> databaseHelperProvider =
    Provider<DatabaseHelper>((Ref ref) => DatabaseHelper.instance);

final Provider<MemoRepository> memoRepositoryProvider =
    Provider<MemoRepository>((Ref ref) {
  return MemoRepository(dbHelper: ref.watch(databaseHelperProvider));
});

final Provider<ModelDownloader> modelDownloaderProvider =
    Provider<ModelDownloader>((Ref ref) => ModelDownloader());

final Provider<NativeAudioDecoder> nativeAudioDecoderProvider =
    Provider<NativeAudioDecoder>((Ref ref) => const NativeAudioDecoder());

final Provider<AsrEngine> asrEngineProvider = Provider<AsrEngine>((Ref ref) {
  if (kUseMockAsrEnv) {
    final MockAsrEngine mock = MockAsrEngine(initialReady: true);
    ref.onDispose(mock.dispose);
    return mock;
  }
  final SherpaAsrEngine engine = SherpaAsrEngine(
    downloader: ref.watch(modelDownloaderProvider),
    decoder: ref.watch(nativeAudioDecoderProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final Provider<ForegroundTaskService> foregroundTaskServiceProvider =
    Provider<ForegroundTaskService>((Ref ref) {
  final ForegroundTaskService svc = ForegroundTaskService();
  ref.onDispose(svc.stopAll);
  return svc;
});

final Provider<ShareExportService> shareExportServiceProvider =
    Provider<ShareExportService>((Ref ref) => const ShareExportService());

/// 主题模式状态（默认浅色 Braun 暖纸白，支持一键切换深色与跟随系统）
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void toggleLightDark() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
  }
}

final NotifierProvider<ThemeModeNotifier, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// 顶部胶囊轻提示（复刻原型 .app-toast）
class ToastState {
  const ToastState({this.message = '', this.visible = false});
  final String message;
  final bool visible;
}

class ToastNotifier extends Notifier<ToastState> {
  Timer? _hideTimer;

  @override
  ToastState build() {
    ref.onDispose(() => _hideTimer?.cancel());
    return const ToastState();
  }

  void show(String message, {Duration duration = const Duration(milliseconds: 2100)}) {
    _hideTimer?.cancel();
    state = ToastState(message: message, visible: true);
    _hideTimer = Timer(duration, () {
      state = ToastState(message: message, visible: false);
    });
  }
}

final NotifierProvider<ToastNotifier, ToastState> toastProvider =
    NotifierProvider<ToastNotifier, ToastState>(ToastNotifier.new);
