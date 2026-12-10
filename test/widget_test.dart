import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:voxtrace/app.dart';
import 'package:voxtrace/data/database_helper.dart';
import 'package:voxtrace/providers/core_providers.dart';
import 'package:voxtrace/providers/detail_provider.dart';
import 'package:voxtrace/providers/memo_list_provider.dart';
import 'package:voxtrace/services/asr/mock_asr_engine.dart';

void main() {
  sqfliteFfiInit();

  group('VoxTrace 引导页、首页列表、未就绪拦截与详情页交互回归测试', () {
    late Directory tempDir;
    late DatabaseHelper dbHelper;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('voxtrace_ui_test_');
      dbHelper = DatabaseHelper(
        factoryOverride: databaseFactoryFfi,
        customDbPath: p.join(tempDir.path, 'ui_test.db'),
      );
    });

    tearDown(() async {
      await dbHelper.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets('本地无模型时进入引导页，点击「先逛逛」后展示琥珀色警告、渲染列表并拦截录音',
        (WidgetTester tester) async {
      final MockAsrEngine unreadyEngine = MockAsrEngine(initialReady: false);
      final ProviderContainer container = ProviderContainer(
        overrides: [
          databaseHelperProvider.overrideWithValue(dbHelper),
          asrEngineProvider.overrideWithValue(unreadyEngine),
        ],
      );
      addTearDown(container.dispose);

      // 在真实异步区完成 SQLite FFI 首次建表与示例种子写入
      await tester.runAsync(() async {
        await container.read(memoListProvider.notifier).ensureLoaded();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const VoxTraceApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. 首次无模型应展示 OnboardingScreen
      expect(find.text('欢迎使用聆微'), findsOneWidget);
      expect(find.text('290 MB · INT4'), findsOneWidget);

      final Finder skipBtn = find.text('先逛逛，稍后下载');
      await tester.ensureVisible(skipBtn);
      await tester.tap(skipBtn);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));

      // 2. 首页琥珀色警告胶囊与 3 条离线示例卡片正常渲染
      expect(find.text('未下载模型 · 去下载'), findsOneWidget);
      expect(find.text('最近转写'), findsOneWidget);
      expect(find.text('3 条记录'), findsOneWidget);
      expect(find.text('Q4 产品复盘周会'), findsOneWidget);

      // 3. 点击卡片可正常离线阅读已转写结果页并呼出转发抽屉
      final String firstMemoId = container.read(memoListProvider).memos.first.id;
      await tester.tap(find.text('Q4 产品复盘周会'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(() async {
        await container.read(detailProvider.notifier).openMemo(firstMemoId);
      });
      await tester.pumpAndSettle();

      expect(find.text('点击左侧时间戳跳转播放 · 点击正文微调错别字'), findsOneWidget);
      expect(find.text('分享与导出'), findsOneWidget);
      expect(find.text('复制全文'), findsOneWidget);

      await tester.tap(find.text('分享与导出'));
      await tester.pumpAndSettle();
      expect(find.text('选择格式后可直存手机文件或转发至应用'), findsOneWidget);
      expect(find.text('SRT 字幕'), findsOneWidget);

      await tester.ensureVisible(find.text('取消'));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // 返回首页
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.runAsync(() async {
        await container.read(detailProvider.notifier).stopPlaybackOnExit();
      });
      await tester.pumpAndSettle();

      // 4. 在未下载模型状态下点击中间麦克风按钮，应被拦截并跳回引导页
      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));

      expect(find.text('欢迎使用聆微'), findsOneWidget);
    });
  });
}
