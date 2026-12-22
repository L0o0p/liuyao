import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:liuyao/services/study_widget.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;
  StudyWidget.enabled = false;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('首次启动先说明统计，点先不参与后仍能看到地图', (tester) async {
    SharedPreferences.setMockInitialValues({});
    LearningAnalytics.skipConsentPrompt = false;
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    expect(find.text('要不要帮忙看看大家卡在哪'), findsOneWidget);
    await tester.tap(find.text('先不参与'));
    await settle(tester);

    expect(find.text('要不要帮忙看看大家卡在哪'), findsNothing);
    expect(find.textContaining('符号基础'), findsWidgets);
    expect(await LearningAnalytics.instance.enabled, isFalse);
  });
}
