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
import 'package:liuyao/widgets/atlas_table_view.dart';
import 'package:liuyao/widgets/di_zhi_liuhe_chart.dart';
import 'package:liuyao/widgets/di_zhi_palm_chart.dart';
import 'package:liuyao/widgets/choice_label.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:liuyao/widgets/wu_xing_diagram.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:liuyao/services/study_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // flutter_test 不加载 rive_native 的动态库，测试界面使用同构图静态占位图。
  Coinny.animationsEnabled = false;
  LearningAnalytics.skipConsentPrompt = true;
  StudyWidget.enabled = false;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('应用默认打开关卡地图，没有底部页签', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.textContaining('符号基础'), findsWidgets);
    expect(find.text('今日学习'), findsNothing);
    expect(find.text('今日'), findsNothing);
    expect(find.text('章节'), findsNothing);
  });

  testWidgets('地图上的当前课，开始后先看本课引入卡，再逐条做选择题', (WidgetTester tester) async {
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

  testWidgets('地图顶栏到期复习：有到期时显示复习入口，当前课跟着地图进度', (WidgetTester tester) async {
    final past = DateTime.now().subtract(const Duration(days: 1));
    SharedPreferences.setMockInitialValues({
      'schema_version': 5,
      'lesson:wuxing_sheng': jsonEncode({'completedAt': 1, 'updatedAt': 1}),
      for (final key in LessonPath.byId('wuxing_sheng')!.itemKeys)
        'srs:$key': jsonEncode(
          SrsCard(
            itemKey: key,
            state: SrsState.review,
            dueAt: past,
            intervalDays: 1,
            updatedAt: 1,
          ).toJson(),
        ),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.textContaining('复习 '), findsOneWidget);
    expect(find.text('第 2 课，共 3 课'), findsOneWidget);
    expect(find.text('五行相克'), findsWidgets);
  });

  testWidgets('没有到期复习时，地图顶栏不显示复习入口', (WidgetTester tester) async {
    final future = DateTime.now().add(const Duration(days: 1));
    SharedPreferences.setMockInitialValues({
      'schema_version': 5,
      'lesson:wuxing_sheng': jsonEncode({'completedAt': 1, 'updatedAt': 1}),
      for (final key in LessonPath.byId('wuxing_sheng')!.itemKeys)
        'srs:$key': jsonEncode(
          SrsCard(
            itemKey: key,
            state: SrsState.review,
            dueAt: future,
            intervalDays: 1,
            updatedAt: 1,
          ).toJson(),
        ),
    });
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.textContaining('复习 '), findsNothing);
  });

  testWidgets('打完一课点亮节点，完成页之后地图前进到下一课', (WidgetTester tester) async {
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
    await tester.pumpAndSettle();
    // 每日首次完课会先经过独立连胜庆祝页，再点继续回到地图。
    if (find.text('天连胜').evaluate().isNotEmpty) {
      await tester.tap(find.text('继续'));
      await tester.pumpAndSettle();
    }
    expect(find.text('第 2 课，共 3 课'), findsOneWidget);
    expect(find.text('五行相克'), findsWidgets);
  });

  testWidgets('地支手册用指诀掌图，点口诀灯会提示', (WidgetTester tester) async {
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
    expect(find.byType(DiZhiPalmChart), findsOneWidget);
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

    await tester.tap(find.bySemanticsLabel('单元手册'));
    await tester.pumpAndSettle();

    expect(find.byType(WuXingDiagram), findsWidgets);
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

    expect(find.textContaining('符号基础 · 第 1 单元'), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1600),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.textContaining('符号基础 · 第 1 单元'), findsNothing);
  });

  testWidgets('当前课滑出屏幕时出现回到当前课按钮，点了滚回去', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.bySemanticsLabel(RegExp('回到当前课程')), findsNothing);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1600),
    );
    await tester.pumpAndSettle();

    final upButton = find.bySemanticsLabel('回到当前课程（向上）');
    expect(upButton, findsOneWidget);

    await tester.tap(upButton);
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel(RegExp('回到当前课程')), findsNothing);
    expect(find.textContaining('符号基础 · 第 1 单元'), findsOneWidget);
  });

  testWidgets('从地图顶栏进我的页：里程碑、薄弱点、设置，没有词条掌握度', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.byIcon(Icons.person_outline));
    await settle(tester);
    await tester.pumpAndSettle();

    expect(find.text('里程碑'), findsOneWidget);
    expect(find.text('薄弱点'), findsOneWidget);
    expect(find.text('学习提醒'), findsOneWidget);
    expect(find.text('整体掌握度'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('导出学习数据'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('导出学习数据'), findsOneWidget);
    expect(find.text('导入学习数据'), findsOneWidget);
    // 列表高度是按已建出的条目估算的，先让布局稳定，滚动位置才会回到真实范围内。
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('清空全部卡片'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('清空全部卡片'), findsOneWidget);
  });

  testWidgets('我的页薄弱点列出答错最多的知识点', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'schema_version': 5,
      'srs:wuxing_sheng:木': jsonEncode(
        SrsCard(
          itemKey: 'wuxing_sheng:木',
          state: SrsState.learning,
          dueAt: DateTime.now(),
          intervalDays: 0,
          lapses: 3,
          updatedAt: 1,
        ).toJson(),
      ),
    });
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.byIcon(Icons.person_outline));
    await settle(tester);
    await tester.pumpAndSettle();

    expect(find.text('薄弱点'), findsOneWidget);
    expect(find.textContaining('五行 木 所生的是什么五行？'), findsOneWidget);
    expect(find.text('错 3 次'), findsOneWidget);
    expect(find.text('去练这些'), findsOneWidget);
  });

  testWidgets('天干阴阳五行课画成取象图，只包含这一课的干', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('tiangan_jia_ding')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.text('阳 · 外放、刚强'), findsOneWidget);
    expect(find.textContaining('Yang'), findsNothing);
    expect(find.text('参天大树'), findsOneWidget);
    expect(find.text('灯烛之火'), findsOneWidget);
    expect(find.text('高山岩石'), findsNothing);
    expect(find.text('甲'), findsOneWidget);
  });

  testWidgets('天干方位课画成上南下北的方位盘', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('tiangan_direction')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.text('甲乙'), findsOneWidget);
    expect(find.text('丙丁'), findsOneWidget);
    expect(find.text('戊己'), findsOneWidget);
    expect(find.text('庚辛'), findsOneWidget);
    expect(find.text('壬癸'), findsOneWidget);
    expect(find.text('王'), findsNothing);
    expect(find.text('东'), findsOneWidget);
    expect(find.text('南'), findsOneWidget);
    expect(find.text('方位'), findsNothing);
  });

  testWidgets('天干手册在对照表前放完整取象图', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ChapterDetailScreen(chapter: Chapters.byId('tiangan')!),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('江河湖海'), findsOneWidget);
    expect(find.text('雨露云雾'), findsOneWidget);
    expect(find.text('天干属性'), findsOneWidget);
  });

  testWidgets('地支阴阳五行课画成取象图，只包含这一课的支', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('dizhi_mu_huo')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.text('虎'), findsOneWidget);
    expect(find.text('马'), findsOneWidget);
    expect(find.text('猴'), findsNothing);
    expect(find.text('山林猛虎'), findsNothing);
    expect(find.text('寅'), findsOneWidget);
  });

  testWidgets('地支方位课画成上南下北的方位盘', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('dizhi_direction')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.text('午'), findsOneWidget);
    expect(find.text('子'), findsOneWidget);
    expect(find.text('卯'), findsOneWidget);
    expect(find.text('酉'), findsOneWidget);
    expect(find.text('丑寅'), findsOneWidget);
    expect(find.text('东北'), findsOneWidget);
    expect(find.text('方位'), findsNothing);
  });

  testWidgets('地支月份课画成四季方位轮', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('dizhi_month')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.text('午'), findsOneWidget);
    expect(find.text('五月'), findsOneWidget);
    expect(find.text('寅'), findsOneWidget);
    expect(find.text('正月'), findsOneWidget);
    expect(find.text('子'), findsOneWidget);
    expect(find.text('十一月'), findsOneWidget);
    expect(find.text('春'), findsOneWidget);
    expect(find.text('夏'), findsOneWidget);
    expect(find.text('秋'), findsOneWidget);
    expect(find.text('冬'), findsOneWidget);
    expect(find.text('南'), findsOneWidget);
    expect(find.text('北'), findsOneWidget);
    expect(find.text('月份'), findsNothing);
  });

  testWidgets('地支指诀课用掌心图', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('zhijue_yin_wei')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.byType(DiZhiPalmChart), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is AssetImage,
      ),
      findsOneWidget,
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, DiZhiPalmChart.asset);
    expect(find.text('指节'), findsNothing);
  });

  testWidgets('六合课用地支六合图', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('liuhe')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.byType(DiZhiLiuHeChart), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, DiZhiLiuHeChart.asset);
    expect(find.text('相合'), findsNothing);
  });

  testWidgets('地支时段课画成时钟', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final table = LessonPath.byId('dizhi_hour')!.tables.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: AtlasTableView(table: table)),
      ),
    );
    expect(find.text('午'), findsOneWidget);
    expect(find.text('11-13点'), findsOneWidget);
    expect(find.text('子'), findsOneWidget);
    expect(find.text('23-1点'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('时辰'), findsNothing);
    expect(LessonPath.byId('dizhi_time'), isNull);
    expect(find.text('酉'), findsOneWidget);
    expect(find.text('17-19点'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('时段'), findsNothing);
  });

  testWidgets('地支手册在对照表前放完整取象图', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ChapterDetailScreen(chapter: Chapters.byId('dizhi')!),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('龙'), findsOneWidget);
    expect(find.text('猪'), findsOneWidget);
    expect(find.text('地支属性'), findsOneWidget);
  });

  testWidgets('刑冲合害总谱多张表共享地支首列不丢字，并显示刑害破小字说明', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ChapterDetailScreen(chapter: Chapters.byId('xingchonghehai')!),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('较少使用刑、害、破'), findsOneWidget);
    // 六冲、六害、相破各 12 行（每张表左右列各出现一次「子」），加上六合图里的「子」
    expect(find.text('子'), findsAtLeastNWidgets(6));
    // 自刑表有辰午酉亥 4 行，检查「辰」在六冲(2)+自刑(1)+六害(2)+相破(2) 中都能渲染
    expect(find.text('辰'), findsAtLeastNWidgets(7));
  });
}
