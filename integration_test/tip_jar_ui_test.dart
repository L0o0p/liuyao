import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  testWidgets('模拟器上打开打赏卡片并看到三档', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await settle(tester);

    await tester.tap(find.byIcon(Icons.person_outline));
    await settle(tester);

    await tester.scrollUntilVisible(
      find.text('请爻爻喝杯茶'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('请爻爻喝杯茶'));
    await settle(tester);
    expect(find.text('请爻爻喝杯茶'), findsOneWidget);

    await tester.tap(find.text('请爻爻喝杯茶'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 2));

    expect(find.bySemanticsLabel('中杯'), findsOneWidget);
    expect(find.bySemanticsLabel('大杯'), findsOneWidget);
    expect(find.bySemanticsLabel('超大杯'), findsOneWidget);
    expect(find.text('我要这个中杯'), findsOneWidget);
  });
}
