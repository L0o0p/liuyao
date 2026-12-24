import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/chapters.dart';
import 'package:liuyao/screens/chapter_tables_screen.dart';
import 'package:liuyao/theme/app_theme.dart';
import 'package:liuyao/widgets/tactile.dart';

void main() {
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
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: ChapterTablesScreen(chapter: Chapters.all.first),
      ));
      await tester.pumpAndSettle();

      final header = tester.getRect(find.byType(DetailHeader));
      expect(header.width, lessThanOrEqualTo(AppContent.maxWidth));
      expect(header.center.dx, closeTo(size.width / 2, 1));
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(SingleChildScrollView).first,
          const Offset(0, -400));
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
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: Builder(builder: (context) {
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
        })),
      ));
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
