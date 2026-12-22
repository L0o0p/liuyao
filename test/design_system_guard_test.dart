import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/theme/app_theme.dart';
import 'package:liuyao/widgets/tactile.dart';

/// 设计系统守卫测试（Shift Left）：
/// 把“共享组件不得在页面里分叉或退回原生控件”的约束前置到单测阶段，
/// 避免某个页面单独升级了视觉，其他页面仍停留在旧样式。
void main() {
  group('Design system guard: progress bars', () {
    final screensDir = Directory('lib/screens');
    final screenFiles = screensDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    test('screens must not use raw LinearProgressIndicator', () {
      final violations = <String>[];
      for (final file in screenFiles) {
        final content = file.readAsStringSync();
        if (RegExp(r'\bLinearProgressIndicator\s*\(').hasMatch(content)) {
          violations.add(file.path);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            '请统一使用 lib/widgets/tactile.dart 中的 TactileProgressBar，不要在页面里裸用 LinearProgressIndicator。',
      );
    });

    test('screens must not define private/custom *ProgressBar widgets', () {
      final violations = <String>[];
      final pattern = RegExp(r'class\s+_?\w*ProgressBar\b');
      for (final file in screenFiles) {
        final content = file.readAsStringSync();
        if (pattern.hasMatch(content)) {
          violations.add(file.path);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            '进度条样式请统一沉淀在 lib/widgets/tactile.dart 的 TactileProgressBar 中，不要在单个页面内另起炉灶。',
      );
    });
  });

  group('TactileProgressBar rendering', () {
    testWidgets('renders pill-rounded fill with 2px tactile border', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: TactileProgressBar(value: 0.25, animate: false),
              ),
            ),
          ),
        ),
      );

      // 外层轨道：2px 棕褐描边 + 实色底影
      final trackContainer = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(TactileProgressBar),
              matching: find.byType(Container),
            )
            .first,
      );
      final trackDecoration = trackContainer.decoration! as BoxDecoration;
      expect(trackDecoration.borderRadius, BorderRadius.circular(999));
      expect(
        trackDecoration.border,
        Border.all(color: AppColors.border, width: 2),
      );
      expect(trackDecoration.boxShadow, isNotEmpty);

      // 填充条：自身也是全圆角胶囊（避免右端直角截断）
      final fillContainer = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(TactileProgressBar),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      final fillDecoration = fillContainer.decoration! as BoxDecoration;
      expect(fillDecoration.borderRadius, BorderRadius.circular(999));
      expect(fillDecoration.color, AppColors.stageSymbols);
    });

    testWidgets('handles boundary values 0.0 and 1.0 cleanly', (tester) async {
      for (final value in [0.0, 1.0, -0.5, 1.5]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 200,
                  child: TactileProgressBar(
                    value: value,
                    animate: false,
                    pulseTick: 1,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });
  });
}
