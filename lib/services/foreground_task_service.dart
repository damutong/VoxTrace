import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'share_export_service.dart';

@pragma('vm:entry-point')
void startVoxTraceForegroundCallback() {
  FlutterForegroundTask.setTaskHandler(_VoxTraceRecordingTaskHandler());
}

class _VoxTraceRecordingTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}

/// Android 前台服务（microphone 类型）锁屏不断录保活与防息屏（WakeLock）管理
class ForegroundTaskService {
  bool _initialized = false;
  bool _wakelockEnabled = false;

  bool get isWakelockEnabled => _wakelockEnabled;

  void ensureInitialized() {
    if (_initialized || !Platform.isAndroid) {
      return;
    }
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'voxtrace_offline_rec',
        channelName: '聆微本地离线录音',
        channelDescription: '保障会议锁屏或切后台期间麦克风持续本地录音不断录',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(5000),
        // Android 15 严禁在开机广播中自动拉起 microphone 前台服务
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
    _initialized = true;
  }

  /// 动态申请 Android 13+ 常驻通知栏权限（麦克风权限由 AudioRecorder.hasPermission 原生申请）
  Future<void> requestNotificationPermissionIfNeeded() async {
    if (!Platform.isAndroid) {
      return;
    }
    try {
      final NotificationPermission status =
          await FlutterForegroundTask.checkNotificationPermission();
      if (status != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
    } catch (_) {}
  }

  Future<void> startRecordingForegroundService() async {
    if (!Platform.isAndroid) {
      return;
    }
    ensureInitialized();
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.updateService(
        notificationTitle: '聆微正在本地离线录音',
        notificationText: '00:00:00 · 锁屏不断录 · 0 云端上传',
      );
      return;
    }
    await FlutterForegroundTask.startService(
      serviceId: 1001,
      serviceTypes: const <ForegroundServiceTypes>[
        ForegroundServiceTypes.microphone,
      ],
      notificationTitle: '聆微正在本地离线录音',
      notificationText: '00:00:00 · 锁屏不断录 · 0 云端上传',
      callback: startVoxTraceForegroundCallback,
    );
  }

  Future<void> updateNotificationTimer({
    required int elapsedSeconds,
    required bool isPaused,
  }) async {
    if (!Platform.isAndroid) {
      return;
    }
    if (!(await FlutterForegroundTask.isRunningService)) {
      return;
    }
    final String timer = VoxTraceFormatters.formatTimer(elapsedSeconds);
    await FlutterForegroundTask.updateService(
      notificationTitle: isPaused ? '聆微已暂停离线录音' : '聆微正在本地离线录音',
      notificationText: '$timer · 锁屏不断录 · 0 云端上传',
    );
  }

  Future<void> setWakelock(bool enabled) async {
    _wakelockEnabled = enabled;
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // 忽略桌面或测试环境不支持异常
    }
  }

  Future<void> stopAll() async {
    if (_wakelockEnabled) {
      await setWakelock(false);
    }
    if (Platform.isAndroid) {
      try {
        if (await FlutterForegroundTask.isRunningService) {
          await FlutterForegroundTask.stopService();
        }
      } catch (_) {}
    }
  }
}
