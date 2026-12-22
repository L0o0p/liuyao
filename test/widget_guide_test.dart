import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:liuyao/services/study_widget.dart';
import 'package:liuyao/services/widget_guide.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;
  StudyWidget.enabled = false;
  LearningAnalytics.skipConsentPrompt = true;

  tearDown(() {
    StudyWidget.debugInstalledCheck = null;
  });

  Future<void> withPlatform(
    TargetPlatform platform,
    Future<void> Function() body,
  ) async {
    debugDefaultTargetPlatformOverride = platform;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Map<String, Object> firstLessonDone({int streakDays = 1}) {
    final now = DateTime.now();
    return {
      'schema_version': 6,
      'lesson:${LessonPath.lessons.first.id}': jsonEncode({
        'completedAt': 100,
        'updatedAt': 100,
      }),
      for (var i = 0; i < streakDays; i++)
        'day:${StorageService.dayStamp(now.subtract(Duration(days: i)))}':
            jsonEncode({'studied': true, 'frozen': false, 'updatedAt': 100}),
    };
  }

  test('完成第一节课或连胜到 2 天才够格自动提醒', () {
    expect(WidgetGuide.isEligible(completed: {}, streak: 1), isFalse);
    expect(
      WidgetGuide.isEligible(
        completed: {LessonPath.lessons.first.id},
        streak: 1,
      ),
      isTrue,
    );
    expect(WidgetGuide.isEligible(completed: {}, streak: 2), isTrue);
  });

  testWidgets('iOS 完成第一节课后回到地图会弹出添加小组件说明', (WidgetTester tester) async {
    await withPlatform(TargetPlatform.iOS, () async {
      SharedPreferences.setMockInitialValues(firstLessonDone());
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp());
      await settle(tester);

      expect(find.text('把连胜放到桌面'), findsOneWidget);
      expect(find.text('长按桌面空白处'), findsOneWidget);
      expect(find.text('点左上角加号'), findsOneWidget);
      expect(find.text('搜「爻爻爻」'), findsOneWidget);
      expect(find.text('选小号，加到桌面'), findsOneWidget);

      await tester.tap(find.text('知道了'));
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const MyApp());
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsNothing);
    });
  });

  testWidgets('关掉后隔天还会再提醒一次，第三次不再自动弹', (WidgetTester tester) async {
    await withPlatform(TargetPlatform.iOS, () async {
      final yesterday = StorageService.dayStamp(
        DateTime.now().subtract(const Duration(days: 1)),
      );
      SharedPreferences.setMockInitialValues({
        ...firstLessonDone(),
        WidgetGuide.autoCountKey: 1,
        WidgetGuide.lastAutoDayKey: yesterday,
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp());
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsOneWidget);

      await tester.tap(find.text('知道了'));
      await settle(tester);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const MyApp());
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsNothing);
    });
  });

  testWidgets('已经装了小组件就不自动弹', (WidgetTester tester) async {
    await withPlatform(TargetPlatform.iOS, () async {
      StudyWidget.debugInstalledCheck = () async => true;
      SharedPreferences.setMockInitialValues(firstLessonDone());
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp());
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsNothing);
    });
  });

  testWidgets('Android 不弹引导，我的页也没有入口', (WidgetTester tester) async {
    await withPlatform(TargetPlatform.android, () async {
      SharedPreferences.setMockInitialValues(firstLessonDone());
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp());
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsNothing);

      await tester.tap(find.byTooltip('我的'));
      await settle(tester);
      expect(find.text('添加桌面小组件'), findsNothing);
    });
  });

  testWidgets('iOS 我的页可以随时再看添加说明', (WidgetTester tester) async {
    await withPlatform(TargetPlatform.iOS, () async {
      SharedPreferences.setMockInitialValues({
        ...firstLessonDone(),
        WidgetGuide.autoCountKey: 2,
        WidgetGuide.lastAutoDayKey: StorageService.dayStamp(DateTime.now()),
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp());
      await settle(tester);
      expect(find.text('把连胜放到桌面'), findsNothing);

      await tester.tap(find.byTooltip('我的'));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.text('添加桌面小组件'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('添加桌面小组件'));
      await settle(tester);

      expect(find.text('把连胜放到桌面'), findsOneWidget);
      expect(find.text('搜「爻爻爻」'), findsOneWidget);
    });
  });
}
