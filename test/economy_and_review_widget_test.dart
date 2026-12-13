import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:liuyao/widgets/choice_label.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;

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

    // 完成页展示 +15 铜钱（基础 +10 · 全对 +5）。
    expect(find.text('+15 铜钱'), findsOneWidget);
    expect(find.textContaining('全对 +5'), findsOneWidget);

    await tester.tap(find.text('继续'));
    await settle(tester);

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
}
