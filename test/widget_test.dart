import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/chapters.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/screens/chapter_detail_screen.dart';
import 'package:liuyao/screens/study_session_screen.dart';
import 'package:liuyao/theme/app_theme.dart';
import 'package:liuyao/widgets/choice_label.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('应用默认打开今日学习，页签是今日、章节、我的', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.text('今日学习'), findsOneWidget);
    expect(find.text('今日'), findsOneWidget);
    expect(find.text('章节'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
    expect(find.text('学习'), findsNothing);
    expect(find.text('图鉴'), findsNothing);
    expect(find.text('进度'), findsNothing);
  });

  testWidgets('今日页显示下一课，开始后先看本课引入卡，再逐条做选择题', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.text('下一课：五行相生'), findsOneWidget);
    expect(find.text('今天没有到期的复习'), findsOneWidget);
    await tester.ensureVisible(find.text('开始这一课'));
    await tester.tap(find.text('开始这一课'));
    await settle(tester);
    await settle(tester);

    expect(find.text('第 1 课，共 3 课'), findsOneWidget);
    expect(find.text('五行相生'), findsWidgets);
    expect(find.text('木生火，火生土，土生金，金生水，水生木。'), findsOneWidget);

    await tester.tap(find.text('开始'));
    await settle(tester);

    expect(find.textContaining('所生的是什么五行？'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNWidgets(4));
    expect(find.text('记住了，开始答题'), findsNothing);
    expect(find.text('1/10'), findsOneWidget);
  });

  testWidgets('今日页按地图进度显示下一课，只复习到期的卡', (WidgetTester tester) async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'schema_version': 5,
      'lesson:wuxing_sheng': jsonEncode({'completedAt': 1, 'updatedAt': 1}),
      for (final key in LessonPath.byId('wuxing_sheng')!.itemKeys)
        'srs:$key': jsonEncode(
          SrsCard(
            itemKey: key,
            state: SrsState.review,
            dueAt: now.add(const Duration(days: 1)),
            intervalDays: 1,
            updatedAt: 1,
          ).toJson(),
        ),
    });
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.text('今天没有到期的复习'), findsOneWidget);
    expect(find.text('下一课：五行相克'), findsOneWidget);
    expect(find.text('开始复习'), findsNothing);
  });

  testWidgets('打完一课点亮节点，完成页之后地图前进到下一课', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.text('章节'));
    await settle(tester);
    final start = find.text('开始');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始'));
    await tester.pumpAndSettle();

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
    await settle(tester);

    expect(find.text('本课完成'), findsOneWidget);
    expect(find.text('五行生克'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(await StorageService.loadCompletedLessons(), {'wuxing_sheng'});

    await tester.tap(find.text('继续'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.text('第 2 课，共 3 课'), findsOneWidget);
    expect(find.text('五行相克'), findsWidgets);
  });

  testWidgets('地支掌诀点选后提示节位，并和属性表联动', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ChapterDetailScreen(chapter: Chapters.byId('dizhi')!),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.lightbulb));
    await settle(tester);
    expect(find.textContaining('口诀：'), findsOneWidget);

    final unnamed = find.text('无名指').first;
    await tester.ensureVisible(unnamed);
    await tester.pump();
    await tester.tap(unnamed);
    await settle(tester);
    expect(find.text('子：无名指 根部'), findsOneWidget);
  });

  testWidgets('做题时查表打开本章对照表，返回后还在原题', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: StudySessionScreen(
          title: '测试',
          loadItemKeys: () async => ['gan_wuxing:甲'],
        ),
      ),
    );
    await settle(tester);

    expect(find.text('记住了，开始答题'), findsOneWidget);
    await tester.tap(find.text('查表'));
    await tester.pumpAndSettle();
    expect(find.text('天干属性'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('记住了，开始答题'), findsOneWidget);

    await tester.tap(find.text('记住了，开始答题'));
    await settle(tester);
    expect(find.text(choiceLabel('木')), findsOneWidget);
    final wrong = ['火', '土', '金', '水'].firstWhere(
      (option) => find
          .widgetWithText(ElevatedButton, choiceLabel(option))
          .evaluate()
          .isNotEmpty,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, choiceLabel(wrong)));
    await settle(tester);
    expect(find.text('错误'), findsOneWidget);

    final lookup = find.widgetWithText(OutlinedButton, '查表');
    await tester.ensureVisible(lookup);
    await tester.tap(lookup);
    await tester.pumpAndSettle();
    expect(find.text('天干属性'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('错误'), findsOneWidget);
    expect(find.text('下一题'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('答错不增加总题数，做完计划里的题就结束', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: StudySessionScreen(
          title: '判断旺相',
          loadItemKeys: () async => ['wangxiang:旺', 'wangxiang:相'],
        ),
      ),
    );
    await settle(tester);

    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(find.text('记住了，开始答题'));
    await settle(tester);
    expect(find.text('1/2'), findsOneWidget);

    const states = ['旺', '相', '休', '囚', '死'];
    final wrong = states.firstWhere(
      (option) =>
          option != '旺' &&
          find.widgetWithText(ElevatedButton, option).evaluate().isNotEmpty,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, wrong));
    await settle(tester);
    expect(find.text('错误'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);

    final next = find.text('下一题');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);

    await tester.tap(find.text('记住了，开始答题'));
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, '相'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('本次练完了'), findsOneWidget);
    expect(find.text('3/2'), findsNothing);
    expect(find.text('2/3'), findsNothing);
  });

  testWidgets('摇卦方法用铜钱图解，装爻从下往上', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ChapterDetailScreen(chapter: Chapters.byId('yaogua')!),
      ),
    );
    await settle(tester);

    expect(find.text('摇卦方法核心口诀'), findsOneWidget);
    expect(find.text('三个背面'), findsOneWidget);
    expect(find.textContaining('老阳变阴'), findsOneWidget);
    expect(find.text('○'), findsOneWidget);
    expect(find.text('从下往上装卦'), findsOneWidget);
    expect(find.text('初爻（起卦根基）'), findsOneWidget);
    expect(find.textContaining('老变少不变'), findsOneWidget);
    expect(find.text('练这一章'), findsOneWidget);
  });

  testWidgets('章节页是课程地图：单元分段，当前课弹出开始卡，锁住的课点不开', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.text('章节'));
    await settle(tester);

    expect(find.text('关卡地图'), findsOneWidget);
    expect(find.textContaining('符号基础'), findsWidgets);
    expect(find.text('第 1 单元 · 五行生克'), findsOneWidget);
    expect(find.text('第 2 单元 · 天干'), findsOneWidget);
    final first = tester.getTopLeft(find.text('第 1 单元 · 五行生克')).dy;
    final second = tester.getTopLeft(find.text('第 2 单元 · 天干')).dy;
    expect(first, lessThan(second));
    expect(find.text('第 1 课，共 3 课'), findsOneWidget);
    expect(find.text('0/3'), findsOneWidget);

    final locked = find.bySemanticsLabel('五行相克');
    await tester.ensureVisible(locked);
    await tester.pumpAndSettle();
    await tester.tap(locked);
    await tester.pump();
    expect(find.text('先完成前面的课'), findsOneWidget);
    expect(find.text('第 2 课，共 3 课'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('单元横幅的手册按钮打开本章对照表和练习入口', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.text('章节'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('单元手册'));
    await tester.pumpAndSettle();

    expect(find.text('生与克'), findsOneWidget);
    expect(find.text('练这一章'), findsOneWidget);
  });

  testWidgets('往下刷过当前单元后，顶栏换成新单元', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.text('章节'));
    await settle(tester);

    expect(find.text('符号基础 · 第 1 单元'), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1600),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('符号基础 · 第 1 单元'), findsNothing);
  });

  testWidgets('我的页有连续学习、整体掌握度和导入导出', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.text('我的'));
    await settle(tester);

    expect(find.text('连续学习 0 天', findRichText: true), findsOneWidget);
    expect(find.text('学习提醒'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('导出学习数据'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('整体掌握度'), findsOneWidget);
    expect(find.text('导出学习数据'), findsOneWidget);
    expect(find.text('导入学习数据'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('清空全部卡片'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('清空全部卡片'), findsOneWidget);
  });
}
