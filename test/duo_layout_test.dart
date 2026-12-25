import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/atlas_tables.dart';
import 'package:liuyao/models/question.dart';
import 'package:liuyao/screens/mine_screen.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:liuyao/services/study_widget.dart';
import 'package:liuyao/theme/app_theme.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:liuyao/widgets/flip_card.dart';
import 'package:liuyao/widgets/lesson_intro_card.dart';
import 'package:liuyao/widgets/tactile.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outerPortrait = Size(466, 678);
const _outerLandscape = Size(678, 466);
const _innerPortrait = Size(669, 951);
const _innerLandscape = Size(951, 669);

void _useWindow(
  WidgetTester tester,
  Size size, {
  List<DisplayFeature> features = const [],
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.displayFeatures = features;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDisplayFeatures);
}

Widget _app(Widget home) {
  return MaterialApp(theme: buildAppTheme(), home: home);
}

Widget _intro() {
  final chapter = wuXingAtlas();
  return Scaffold(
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;
  LearningAnalytics.skipConsentPrompt = true;
  StudyWidget.enabled = false;

  testWidgets('Duo 矮窗口课前页能同时看到图示和口诀', (tester) async {
    for (final size in const [
      _outerPortrait,
      _outerLandscape,
      _innerLandscape,
    ]) {
      _useWindow(tester, size);
      await tester.pumpWidget(_app(_intro()));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.textContaining('木生火')).bottom,
        lessThan(tester.getRect(find.byType(TactileButton)).top),
        reason: '$size',
      );
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('Duo 内屏横屏我的页分两栏，外屏和内屏竖屏单栏', (tester) async {
    for (final (size, twoColumns) in const [
      (_innerLandscape, true),
      (_innerPortrait, false),
      (_outerPortrait, false),
      (_outerLandscape, false),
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

  testWidgets('竖折痕时课前内容留在左半边', (tester) async {
    const fold = DisplayFeature(
      bounds: Rect.fromLTWH(455, 0, 42, 669),
      type: DisplayFeatureType.fold,
      state: DisplayFeatureState.postureHalfOpened,
    );
    _useWindow(tester, _innerLandscape, features: const [fold]);
    await tester.pumpWidget(_app(_intro()));
    await tester.pumpAndSettle();

    final button = tester.getRect(find.byType(TactileButton));
    expect(button.right, lessThanOrEqualTo(fold.bounds.left + 1));
    expect(button.left, greaterThanOrEqualTo(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('竖折痕时我的页两栏分居折痕两侧', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const fold = DisplayFeature(
      bounds: Rect.fromLTWH(455, 0, 42, 669),
      type: DisplayFeatureType.fold,
      state: DisplayFeatureState.postureHalfOpened,
    );
    _useWindow(tester, _innerLandscape, features: const [fold]);
    await tester.pumpWidget(_app(MineScreen(key: UniqueKey())));
    await tester.pumpAndSettle();

    expect(find.byType(ListView), findsNothing);
    final progress = tester.getRect(find.text('里程碑'));
    final settings = tester.getRect(find.text('学习提醒'));
    expect(progress.right, lessThanOrEqualTo(fold.bounds.left + 1));
    expect(settings.left, greaterThanOrEqualTo(fold.bounds.right - 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('横折痕时题卡移到折痕下方', (tester) async {
    const fold = DisplayFeature(
      bounds: Rect.fromLTWH(0, 455, 669, 42),
      type: DisplayFeatureType.fold,
      state: DisplayFeatureState.postureHalfOpened,
    );
    _useWindow(tester, _innerPortrait, features: const [fold]);
    final question = Question(
      text: '甲属什么？',
      options: const ['木', '火', '土', '金'],
      correctAnswer: '木',
    );
    await tester.pumpWidget(
      _app(
        Scaffold(body: FlipCard(question: question)),
      ),
    );
    await tester.pumpAndSettle();

    final card = tester.getRect(find.byType(TactileCard));
    expect(card.top, greaterThanOrEqualTo(fold.bounds.bottom - 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('竖折痕时弹窗落在折痕一侧', (tester) async {
    const fold = DisplayFeature(
      bounds: Rect.fromLTWH(455, 0, 42, 669),
      type: DisplayFeatureType.fold,
      state: DisplayFeatureState.postureHalfOpened,
    );
    _useWindow(tester, _innerLandscape, features: const [fold]);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => foldSafeDialog(
                  const AlertDialog(title: Text('标题'), content: Text('说明')),
                ),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    final dialog = tester.getRect(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    );
    final crosses =
        dialog.left < fold.bounds.right && dialog.right > fold.bounds.left;
    expect(crosses, isFalse);
    expect(tester.takeException(), isNull);
  });
}
