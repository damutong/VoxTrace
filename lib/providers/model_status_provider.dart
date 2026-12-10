import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/model_downloader.dart';
import '../models/model_manifest.dart';
import '../services/asr/asr_engine.dart';
import 'core_providers.dart';

class ModelUiState {
  const ModelUiState({
    required this.isInitialized,
    required this.isModelReady,
    required this.showOnboarding,
    required this.selectedMirror,
    required this.isDownloading,
    required this.isVerifying,
    required this.percentage,
    required this.downloadedMB,
    required this.totalMB,
    required this.speedMBps,
    required this.statusText,
    this.errorMessage,
  });

  factory ModelUiState.initial() => ModelUiState(
        isInitialized: false,
        isModelReady: false,
        showOnboarding: false,
        selectedMirror: ModelMirrorSource.modelScope,
        isDownloading: false,
        isVerifying: false,
        percentage: 0,
        downloadedMB: 0.0,
        totalMB: ModelManifest.defaultOfflinePack.totalExpectedMB,
        speedMBps: 0.0,
        statusText: '等待下载离线语音引擎',
      );

  final bool isInitialized;
  final bool isModelReady;
  final bool showOnboarding;
  final ModelMirrorSource selectedMirror;
  final bool isDownloading;
  final bool isVerifying;
  final int percentage;
  final double downloadedMB;
  final double totalMB;
  final double speedMBps;
  final String statusText;
  final String? errorMessage;

  ModelUiState copyWith({
    bool? isInitialized,
    bool? isModelReady,
    bool? showOnboarding,
    ModelMirrorSource? selectedMirror,
    bool? isDownloading,
    bool? isVerifying,
    int? percentage,
    double? downloadedMB,
    double? totalMB,
    double? speedMBps,
    String? statusText,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ModelUiState(
      isInitialized: isInitialized ?? this.isInitialized,
      isModelReady: isModelReady ?? this.isModelReady,
      showOnboarding: showOnboarding ?? this.showOnboarding,
      selectedMirror: selectedMirror ?? this.selectedMirror,
      isDownloading: isDownloading ?? this.isDownloading,
      isVerifying: isVerifying ?? this.isVerifying,
      percentage: percentage ?? this.percentage,
      downloadedMB: downloadedMB ?? this.downloadedMB,
      totalMB: totalMB ?? this.totalMB,
      speedMBps: speedMBps ?? this.speedMBps,
      statusText: statusText ?? this.statusText,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ModelStatusNotifier extends Notifier<ModelUiState> {
  @override
  ModelUiState build() {
    Future<void>.microtask(_checkInitialModelState);
    return ModelUiState.initial();
  }

  Future<void> _checkInitialModelState() async {
    final AsrEngine engine = ref.read(asrEngineProvider);
    final bool ready = await engine.isModelReady();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      isInitialized: true,
      isModelReady: ready,
      showOnboarding: !ready,
      percentage: ready ? 100 : 0,
      downloadedMB: ready ? state.totalMB : 0.0,
      statusText: ready ? '离线语音引擎已就绪' : '开始前，请先将离线语音引擎下载到本机',
    );
  }

  void selectMirror(ModelMirrorSource mirror) {
    if (state.isDownloading) {
      return;
    }
    state = state.copyWith(selectedMirror: mirror, clearError: true);
  }

  /// 用户点击「先逛逛，稍后下载」进入首页（顶部胶囊变琥珀色警告态）
  void skipOnboardingForNow() {
    if (state.isDownloading) {
      ref.read(modelDownloaderProvider).cancelActiveDownload();
    }
    state = state.copyWith(
      showOnboarding: false,
      isDownloading: false,
    );
    ref.read(toastProvider.notifier).show('当前未下载离线模型，录音前需完成下载');
  }

  /// 未就绪态点击录音/导入或点击琥珀色状态胶囊时弹回引导页
  void requireModelOrPromptOnboarding() {
    state = state.copyWith(
      showOnboarding: true,
      clearError: true,
    );
    ref.read(toastProvider.notifier).show('请先下载离线语音引擎后再开始转写');
  }

  Future<void> startDownload() async {
    if (state.isDownloading) {
      return;
    }

    final ModelDownloader downloader = ref.read(modelDownloaderProvider);
    final AsrEngine engine = ref.read(asrEngineProvider);

    state = state.copyWith(
      isDownloading: true,
      isVerifying: false,
      clearError: true,
      statusText: state.selectedMirror == ModelMirrorSource.modelScope
          ? '正在连接魔搭高速节点…'
          : '正在连接全球备用节点…',
    );

    try {
      final dir = await downloader.downloadAndVerify(
        preferredMirror: state.selectedMirror,
        onProgress: (ModelDownloadProgress p) {
          state = state.copyWith(
            isDownloading: true,
            isVerifying: p.isVerifying,
            selectedMirror: p.activeMirror,
            percentage: p.percentage,
            downloadedMB: p.downloadedMB,
            totalMB: p.totalMB > 0 ? p.totalMB : state.totalMB,
            speedMBps: p.speedMBps,
            statusText: p.statusText,
          );
        },
      );

      await engine.loadModel(dir.path);

      state = state.copyWith(
        isDownloading: false,
        isVerifying: false,
        isModelReady: true,
        showOnboarding: false,
        percentage: 100,
        downloadedMB: state.totalMB,
        speedMBps: 0.0,
        statusText: '离线语音引擎已就绪',
      );
      ref.read(toastProvider.notifier).show('离线语音引擎校验完成，现在可开启飞行模式使用');
    } on ModelDownloadCancelledException {
      state = state.copyWith(
        isDownloading: false,
        isVerifying: false,
        statusText: '已暂停下载，下次将从断点继续',
      );
    } on HttpException {
      state = state.copyWith(
        isDownloading: false,
        isVerifying: false,
        errorMessage: '网络连接异常，已保留断点进度，请检查网络或切换节点重试',
        statusText: '下载中断（已保留断点进度）',
      );
      ref.read(toastProvider.notifier).show('下载连接中断，可切换备用源继续断点续传');
    } catch (e) {
      state = state.copyWith(
        isDownloading: false,
        isVerifying: false,
        errorMessage: '$e',
        statusText: '模型校验未通过，请重新下载',
      );
      ref.read(toastProvider.notifier).show('模型校验未通过，请重试');
    }
  }

  /// 在模型管理抽屉中执行全量流式 SHA-256 完整性复检
  Future<void> reverifyInstalledModel() async {
    if (state.isDownloading || state.isVerifying) {
      return;
    }
    state = state.copyWith(
      isVerifying: true,
      statusText: '正在执行本地 SHA-256 完整性校验…',
      clearError: true,
    );
    final bool ok =
        await ref.read(modelDownloaderProvider).verifyInstalledModelIntegrity();
    if (ok) {
      state = state.copyWith(
        isVerifying: false,
        isModelReady: true,
        percentage: 100,
        statusText: 'SHA-256 完整性校验通过',
      );
      ref.read(toastProvider.notifier).show('离线语音引擎 SHA-256 校验通过');
    } else {
      state = state.copyWith(
        isVerifying: false,
        isModelReady: false,
        percentage: 0,
        statusText: '本地模型缺失或损坏，请重新下载',
      );
      ref.read(toastProvider.notifier).show('检测到本地模型不完整，请重新下载');
    }
  }
}

final NotifierProvider<ModelStatusNotifier, ModelUiState> modelStatusProvider =
    NotifierProvider<ModelStatusNotifier, ModelUiState>(
  ModelStatusNotifier.new,
);
