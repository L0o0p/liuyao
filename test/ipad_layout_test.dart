import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/atlas_tables.dart';
import 'package:liuyao/data/chapters.dart';
import 'package:liuyao/models/question.dart';
import 'package:liuyao/screens/chapter_tables_screen.dart';
import 'package:liuyao/screens/mine_screen.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:liuyao/services/study_widget.dart';
import 'package:liuyao/theme/app_theme.dart';
import 'package:liuyao/widgets/choice_label.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:liuyao/widgets/flip_card.dart';
import 'package:liuyao/widgets/lesson_intro_card.dart';
import 'package:liuyao/widgets/tactile.dart';
import 'package:liuyao/widgets/wu_xing_diagram.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _phone = Size(402, 874);
const _iPadPortrait = Size(1032, 1376);
const _iPadLandscape = Size(1376, 1032);

void _useWindow(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Widget _app(Widget home) => MaterialApp(theme: buildAppTheme(), home: home);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;
  LearningAnalytics.skipConsentPrompt = true;
  StudyWidget.enabled = false;

  testWidgets('iPad 上弹窗不会撑满整屏，手机上仍留边距', (tester) async {
    for (final size in const [_iPadLandscape, _iPadPortrait, _phone]) {
      _useWindow(tester, size);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: AlertDialog(
              title: const Text('标题'),
              content: Text('很长的说明文字' * 40),
            ),
          ),
        ),
      );
      final dialog = tester.getSize(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(dialog.width, lessThanOrEqualTo(560));
      expect(dialog.width, lessThan(size.width));
    }
  });

  testWidgets('课前页：iPad 横屏能同时看到图示和口诀，手机图示不缩小', (tester) async {
    final chapter = wuXingAtlas();
    final card = Scaffold(
      body: AppBackground(
        child: LessonIntroCard(
          badge: '第 1 课',
          title: '五行相生',
          subtitle: '看图记顺序',
          tables: [chapter.tables.first],
          mnemonic: '木生火，火生土，土生金，金生水，水生木。',
          onContinue: () {},
        ),
      ),
    );

    _useWindow(tester, _iPadLandscape);
    await tester.pumpWidget(_app(card));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WuXingDiagram)).width, closeTo(485, 1));
    expect(
      tester.getRect(find.textContaining('木生火')).bottom,
      lessThan(tester.getRect(find.byType(TactileButton)).top),
    );

    tester.view.physicalSize = _phone;
    await tester.pumpWidget(_app(card));
    await tester.pumpAndSettle();
    // 402 减去页面边距、卡片内边距和描边。
    expect(tester.getSize(find.byType(WuXingDiagram)).width, closeTo(326, 4));
  });

  testWidgets('练习题卡在 iPad 上下移，答题后题目位置不变', (tester) async {
    final question = Question(
      text: '甲属什么？',
      options: const ['木', '火', '土', '金'],
      correctAnswer: '木',
    );
    Future<double> questionTop(Size size) async {
      _useWindow(tester, size);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: FlipCard(key: UniqueKey(), question: question),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getTopLeft(find.text('甲属什么？')).dy;
    }

    final phoneTop = await questionTop(_phone);
    final iPadTop = await questionTop(_iPadPortrait);
    expect(iPadTop, greaterThan(phoneTop + 150));

    await tester.tap(find.text(choiceLabel('火')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('甲属什么？')).dy, closeTo(iPadTop, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('我的页：iPad 横屏分两栏，竖屏和手机单栏', (tester) async {
    for (final (size, twoColumns) in const [
      (_iPadLandscape, true),
      (_iPadPortrait, false),
      (_phone, false),
    ]) {
      SharedPreferences.setMockInitialValues({});
      _useWindow(tester, size);
      await tester.pumpWidget(_app(MineScreen(key: UniqueKey())));
      await tester.pumpAndSettle();
      expect(
        find.byType(ListView),
        twoColumns ? findsNothing : findsOneWidget,
        reason: '$size',
      );
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('资料页在 iPad 旋转和分屏后仍居中且可以滚动', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (final size in const [
      Size(768, 1024),
      Size(1194, 834),
      Size(1366, 1024),
      Size(375, 1024),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ChapterTablesScreen(chapter: Chapters.all.first),
        ),
      );
      await tester.pumpAndSettle();

      final header = tester.getRect(find.byType(DetailHeader));
      expect(header.width, lessThanOrEqualTo(AppContent.maxWidth));
      expect(header.center.dx, closeTo(size.width / 2, 1));
      expect(tester.takeException(), isNull);

      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('iPad 弹出面板居中且在分屏时缩小', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const panelKey = ValueKey('panel');

    for (final size in const [Size(1194, 834), Size(375, 834)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => const SizedBox(
                      key: panelKey,
                      width: double.infinity,
                      height: 200,
                    ),
                  ),
                  child: const Text('打开'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byKey(panelKey));
      expect(panel.width, lessThanOrEqualTo(640));
      expect(panel.width, lessThanOrEqualTo(size.width));
      expect(panel.center.dx, closeTo(size.width / 2, 1));
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }
  });
}
