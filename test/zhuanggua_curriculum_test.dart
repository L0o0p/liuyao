import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/ba_gua.dart';
import 'package:liuyao/data/chapters.dart';
import 'package:liuyao/data/gua_data.dart';
import 'package:liuyao/data/knowledge_catalog.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/data/shi_ying.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/services/review_planner.dart';
import 'package:liuyao/theme/app_theme.dart';
import 'package:liuyao/widgets/atlas_table_view.dart';
import 'package:liuyao/widgets/ba_gua_icon.dart';
import 'package:liuyao/widgets/flip_card.dart';
import 'package:liuyao/widgets/gua_diagram.dart';
import 'package:liuyao/widgets/wu_xing_diagram.dart';

void main() {
  test('全部 64 卦的寻世诀与认宫诀实时推算和八宫表完全一致', () {
    for (final name in getAllGuaNames()) {
      final deduced = deduceHexagram(name);
      expect(deduced, isNotNull, reason: name);
      expect(deduced!.generation, generationOf(name), reason: name);
      expect(deduced.palace.name, palaceOf(name), reason: name);
    }
  });

  test('老用户残留旧摇卦卡与已完成旧节点不会冲突，后续关卡不回锁', () {
    final now = DateTime(2026, 12, 25);
    final cards = <String, SrsCard>{
      // 旧版已归档的「六次装爻」卡
      'yaogua:初爻': SrsCard(
        itemKey: 'yaogua:初爻',
        state: SrsState.review,
        dueAt: now.subtract(const Duration(days: 1)),
        intervalDays: 3,
        updatedAt: 1,
      ),
      // 保留的旧题型卡
      'gong:乾': SrsCard(
        itemKey: 'gong:乾',
        state: SrsState.review,
        dueAt: now.subtract(const Duration(days: 1)),
        intervalDays: 3,
        updatedAt: 1,
      ),
    };
    final plan = ReviewPlanner.plan(cards: cards, now: now);
    expect(plan.allDueKeys, ['gong:乾']);

    // 假设老用户已通关装卦旧课及后面阶段，仅缺新增的 bagua 和 najia
    final completed = <String>{
      for (final lesson in LessonPath.lessons)
        if (lesson.id != 'bagua' && lesson.id != 'najia') lesson.id,
      'yaogua_lines', // 旧版节点 id 残留在记录里
    };
    expect(LessonPath.current(completed)?.id, 'bagua');
    expect(
      LessonPath.isUnlocked(LessonPath.byId('guagong')!, completed),
      isTrue,
    );
    expect(
      LessonPath.isUnlocked(LessonPath.byId('liuqin')!, completed),
      isTrue,
    );
    expect(
      LessonPath.isUnlocked(LessonPath.byId('wangxiang')!, completed),
      isTrue,
    );
  });

  testWidgets('八经卦、纳甲、寻世应、寻找卦宫的做题卡都带卦象图示', (tester) async {
    final questions = [
      KnowledgeCatalog.baGuaQuestion(trigram: '离', random: Random(1)),
      KnowledgeCatalog.naJiaQuestion(
        trigram: '乾',
        yaoIndex: 1,
        random: Random(1),
      ),
      KnowledgeCatalog.shiYingQuestion(
        shiCi: '归魂',
        guaName: '大有',
        random: Random(1),
      ),
      KnowledgeCatalog.guaGongQuestion(
        palace: '乾',
        guaName: '大有',
        random: Random(1),
      ),
    ];

    for (final q in questions) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: FlipCard(question: q)),
        ),
      );
      expect(find.byType(QuestionGuaVisual), findsOneWidget, reason: q.itemKey);
    }
  });

  testWidgets('八经卦选项左侧带圆章，离坎复用五行火水图标', (tester) async {
    Future<void> pumpTrigram(String trigram) async {
      final question = KnowledgeCatalog.baGuaQuestion(
        trigram: trigram,
        random: Random(1),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: FlipCard(question: question)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BaGuaIcon), findsNWidgets(question.options.length));
    }

    await pumpTrigram('离');
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is WuXingGlyph && widget.element == WuXingElement.fire,
      ),
      findsOneWidget,
    );

    await pumpTrigram('坎');
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is WuXingGlyph && widget.element == WuXingElement.water,
      ),
      findsOneWidget,
    );
  });

  testWidgets('八经卦与纳甲手册渲染专属图谱组件', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                AtlasChapterView(chapter: Chapters.byId('bagua')!.atlas),
                AtlasChapterView(chapter: Chapters.byId('najia')!.atlas),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(BaGuaAtlasChart), findsOneWidget);
    expect(find.byType(NaJiaAtlasChart), findsOneWidget);
    expect(find.text('乾三连'), findsOneWidget);
    expect(find.textContaining('四阳卦'), findsOneWidget);
  });
}
