import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:liuyao/services/sfx_service.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:liuyao/services/study_widget.dart';
import 'package:liuyao/widgets/choice_label.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;
  LearningAnalytics.skipConsentPrompt = true;
  StudyWidget.enabled = false;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('全对打完第一课后发放 15 铜钱并记 1 天连胜，回地图顶栏同步更新且出现巩固练习入口', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.text('开始连胜'), findsOneWidget);
    // 全新未学用户不显示练习入口。
    expect(find.text('练习'), findsNothing);

    final start = find.text('开始');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始'));
    await settle(tester);

    const sheng = {'木': '火', '火': '土', '土': '金', '金': '水', '水': '木'};
    for (var i = 0; i < 10; i++) {
      if (i == 3) {
        // 连续答对 3 题时顶部进度栏显示连击胶囊。
        expect(find.textContaining('3 连对'), findsOneWidget);
      }
      final prompt = tester
          .widget<Text>(find.textContaining('所生的是什么五行？'))
          .data!;
      final element = prompt.split(' ')[1];
      await tester.tap(
        find.widgetWithText(ElevatedButton, choiceLabel(sheng[element]!)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
    }

    // 等待两段式开场特写与铜钱跳字动画收敛：完成页不再混入连胜进度卡，保持清爽。
    await tester.pumpAndSettle();
    expect(find.text('+15 铜钱'), findsOneWidget);
    expect(find.textContaining('全对 +5'), findsOneWidget);
    expect(find.text('全对'), findsOneWidget);
    expect(find.textContaining('今日打卡成功'), findsNothing);

    // 点击继续后进入独立的连胜庆祝页。
    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();
    expect(find.text('天连胜'), findsOneWidget);
    expect(find.textContaining('今日打卡成功'), findsOneWidget);

    // 独立连胜页点击继续回到地图，触发当前课转移到下一课，顶栏同步更新。
    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();

    // 回到地图顶栏：1 天连胜、15 铜钱、无到期时常驻「练习」。
    expect(find.text('1 天'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('练习'), findsOneWidget);
  });

  testWidgets('久未打开且到期卡 >= 5 时弹出欢迎回归软弹层，选择先看地图不强制答题', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final fourDaysAgo = now.subtract(const Duration(days: 4));
    final pastDue = now.subtract(const Duration(days: 1));
    final oldStamp = StorageService.dayStamp(fourDaysAgo);

    SharedPreferences.setMockInitialValues({
      'schema_version': 6,
      'day:$oldStamp': jsonEncode({
        'studied': true,
        'frozen': false,
        'updatedAt': 100,
      }),
      'lesson:wuxing_sheng': jsonEncode({'completedAt': 100, 'updatedAt': 100}),
      for (final key in LessonPath.byId('wuxing_sheng')!.itemKeys)
        'srs:$key': jsonEncode(
          SrsCard(
            itemKey: key,
            state: SrsState.review,
            dueAt: pastDue,
            intervalDays: 1,
            updatedAt: 100,
          ).toJson(),
        ),
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.text('好久不见，欢迎回来！'), findsOneWidget);
    expect(find.text('热身 5 题'), findsOneWidget);
    expect(find.text('先看地图'), findsOneWidget);

    await tester.tap(find.text('先看地图'));
    await settle(tester);

    expect(find.text('好久不见，欢迎回来！'), findsNothing);
    expect(find.text('复习 5'), findsOneWidget);
  });

  testWidgets('点击顶栏连胜可打开面板购买护身符，断签时可花铜钱补救连胜', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final twoDaysAgo = StorageService.dayStamp(
      now.subtract(const Duration(days: 2)),
    );
    final threeDaysAgo = StorageService.dayStamp(
      now.subtract(const Duration(days: 3)),
    );

    SharedPreferences.setMockInitialValues({
      'schema_version': 6,
      'day:$threeDaysAgo': jsonEncode({
        'studied': true,
        'frozen': false,
        'updatedAt': 100,
      }),
      'day:$twoDaysAgo': jsonEncode({
        'studied': true,
        'frozen': false,
        'updatedAt': 100,
      }),
      'economy:wallet': jsonEncode({
        'coins': 180,
        'freezes': 0,
        'updatedAt': 100,
      }),
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await settle(tester);

    // 昨天漏签，顶栏提示「可补连胜」。
    expect(find.text('可补连胜'), findsOneWidget);
    await tester.tap(find.text('可补连胜'));
    await settle(tester);

    expect(find.text('花 100 铜钱补回连胜'), findsOneWidget);
    await tester.tap(find.text('花 100 铜钱补回连胜'));
    await settle(tester);

    // 补救后连胜恢复为 2 天，余额剩 80，再买一个 50 铜钱的护身符。
    expect(find.text('2 天连胜'), findsOneWidget);
    final buyFreezeBtn = find.text('50 铜钱备一个');
    await tester.ensureVisible(buyFreezeBtn);
    await settle(tester);
    await tester.tap(buyFreezeBtn);
    await settle(tester);

    expect(find.textContaining('1/2'), findsOneWidget);
  });

  testWidgets('我的页设置卡片提供互动音效开关并能切换状态', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await SfxService.instance.setEnabled(true);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.byTooltip('我的'));
    await settle(tester);

    final sfxLabel = find.text('互动音效');
    await tester.ensureVisible(sfxLabel);
    await settle(tester);
    expect(sfxLabel, findsOneWidget);
    expect(SfxService.instance.enabled.value, isTrue);

    final sfxSwitch = find.descendant(
      of: find.ancestor(of: sfxLabel, matching: find.byType(Row)),
      matching: find.byType(Switch),
    );
    await tester.tap(sfxSwitch);
    await settle(tester);
    expect(SfxService.instance.enabled.value, isFalse);
  });

  testWidgets('实时动画下：5连对触发 Coinny 喝彩弹条，完课礼花与铜钱跳字动画能自然收敛无泄漏', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await settle(tester);

    final start = find.text('开始');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始'));
    await settle(tester);

    const sheng = {'木': '火', '火': '土', '土': '金', '金': '水', '水': '木'};
    for (var i = 0; i < 10; i++) {
      final prompt = tester
          .widget<Text>(find.textContaining('所生的是什么五行？'))
          .data!;
      final element = prompt.split(' ')[1];
      await tester.tap(
        find.widgetWithText(ElevatedButton, choiceLabel(sheng[element]!)),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 80));
      if (i == 4) {
        // 第 5 题答对瞬间出现五连对喝彩横幅。
        expect(find.textContaining('五连对'), findsOneWidget);
      }
      await settle(tester);
    }

    // 推进并 pumpAndSettle 检验所有有限时长动画（礼花 1350ms、跳字 520ms）自然收敛不超时。
    await tester.pumpAndSettle();
    expect(find.text('+15 铜钱'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });
}
