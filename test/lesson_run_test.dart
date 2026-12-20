import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/services/lesson_run.dart';

/// 按 [answer] 的判定把队列做完，返回出过的题。
List<String> _play(LessonRun run, bool Function(String key, int index) answer) {
  final seen = <String>[];
  var guard = 0;
  while (run.currentKey != null && guard++ < 100) {
    final key = run.currentKey!;
    seen.add(key);
    run.record(correct: answer(key, seen.length - 1));
  }
  return seen;
}

void main() {
  final review = [
    for (var i = 0; i < 20; i++) 'zhi_wuxing:${'子丑寅卯辰巳午未申酉戌亥'[i % 12]}',
  ];

  test('5 条的课：第一轮 5 题，第二轮再 5 题，补 2 道复习题，共 12 题', () {
    final keys = LessonPath.byId('wuxing_sheng')!.itemKeys;
    final run = LessonRun.lesson(
      lessonKeys: keys,
      reviewKeys: ['wuxing_ke:木', 'wuxing_ke:火', 'wuxing_ke:土'],
      random: Random(1),
    );
    expect(run.total, 12);
    final seen = _play(run, (_, _) => true);
    expect(seen, hasLength(12));
    expect(seen.take(5).toSet(), keys.toSet());
    expect(seen.skip(5).take(5).toSet(), keys.toSet());
    expect(seen.skip(10).every((key) => key.startsWith('wuxing_ke:')), isTrue);
  });

  test('课的阶段依次是第一轮、第二轮和补题', () {
    final keys = LessonPath.byId('wuxing_sheng')!.itemKeys;
    final run = LessonRun.lesson(
      lessonKeys: keys,
      reviewKeys: ['wuxing_ke:木', 'wuxing_ke:火', 'wuxing_ke:土'],
      random: Random(1),
    );
    final phases = <String>[];
    var guard = 0;
    while (run.currentKey != null && guard++ < 100) {
      phases.add(run.currentPhase);
      run.record(correct: true);
    }
    expect(phases.take(5), everyElement('first'));
    expect(phases.skip(5).take(5), everyElement('second'));
    expect(phases.skip(10), everyElement('fill'));
  });

  test('没有复习题可补时不补，全 App 第一课只有 10 题', () {
    final keys = LessonPath.byId('wuxing_sheng')!.itemKeys;
    final run = LessonRun.lesson(
      lessonKeys: keys,
      reviewKeys: const [],
      random: Random(2),
    );
    expect(run.total, 10);
    expect(_play(run, (_, _) => true), hasLength(10));
  });

  test('12 条的课不出第二轮，也不补复习题', () {
    final keys = LessonPath.byId('tiangan_wu_gui')!.itemKeys;
    expect(keys, hasLength(12));
    final run = LessonRun.lesson(
      lessonKeys: keys,
      reviewKeys: review,
      random: Random(3),
    );
    expect(run.total, 12);
    expect(_play(run, (_, _) => true).toSet(), keys.toSet());
  });

  test('第一轮答错的知识点优先进第二轮', () {
    final keys = LessonPath.byId('tiangan_jia_ding')!.itemKeys;
    expect(keys, hasLength(8));
    final run = LessonRun.lesson(
      lessonKeys: keys,
      reviewKeys: const [],
      random: Random(4),
    );
    String? missed;
    final seen = _play(run, (key, index) {
      if (index == 0) {
        missed = key;
        return false;
      }
      return true;
    });
    // 第一轮 8 题 + 第二轮 4 题 + 末尾重做 1 题。
    expect(seen, hasLength(13));
    expect(seen.sublist(8, 12), contains(missed));
    expect(seen.last, missed);
  });

  test('答错的题在末尾重做一次，只补一次，总题数随之加一', () {
    final keys = LessonPath.byId('tiangan_wu_gui')!.itemKeys;
    final run = LessonRun.lesson(
      lessonKeys: keys,
      reviewKeys: const [],
      random: Random(5),
    );
    final seen = _play(run, (_, _) => false);
    expect(seen, hasLength(24));
    expect(seen.sublist(12).toSet(), keys.toSet());
    expect(run.currentKey, isNull);
    expect(run.total, 24);
  });

  test('正反向的题不相邻', () {
    final keys = LessonPath.byId('gua_qian_1')!.itemKeys;
    for (var seed = 0; seed < 20; seed++) {
      final run = LessonRun.lesson(
        lessonKeys: keys,
        reviewKeys: const [],
        random: Random(seed),
      );
      final seen = _play(run, (_, _) => true);
      for (var i = 1; i < 8; i++) {
        final a = seen[i - 1];
        final b = seen[i];
        expect(a, isNot(b));
        final mirrored =
            (a.startsWith('gua_to_xiang:乾') && b == 'xiang_to_gua:天天') ||
            (b.startsWith('gua_to_xiang:乾') && a == 'xiang_to_gua:天天');
        expect(mirrored, isFalse, reason: '$seed: $a $b');
      }
    }
  });

  test('测验每课至少 2 题，共 15 题，薄弱的优先', () {
    final unit = LessonPath.unitById('tiangan')!;
    final lessonKeys = [
      for (final lesson in unit.regularLessons) lesson.itemKeys,
    ];
    final now = DateTime(2026, 11, 24);
    final cards = <String, SrsCard>{
      for (final key in unit.itemKeys)
        key: SrsCard(
          itemKey: key,
          state: SrsState.review,
          dueAt: now.add(const Duration(days: 5)),
          intervalDays: 5,
        ),
      'gan_season:甲': SrsCard(
        itemKey: 'gan_season:甲',
        state: SrsState.learning,
        dueAt: now,
        intervalDays: 0,
        lapses: 2,
      ),
    };
    final run = LessonRun.test(
      lessonKeys: lessonKeys,
      cards: cards,
      random: Random(6),
    );
    expect(run.total, 15);
    final seen = _play(run, (_, _) => true);
    expect(seen, hasLength(15));
    expect(seen.toSet(), hasLength(15));
    expect(seen, contains('gan_season:甲'));
    for (final keys in lessonKeys) {
      expect(seen.where(keys.contains).length, greaterThanOrEqualTo(2));
    }
  });

  test('单元不足 15 条时测验全考', () {
    final unit = LessonPath.unitById('wuxing_shengke')!;
    final run = LessonRun.test(
      lessonKeys: [for (final lesson in unit.regularLessons) lesson.itemKeys],
      cards: const {},
      random: Random(7),
    );
    expect(run.total, 10);
  });

  test('补足用本单元已完成的其他课；单元第一课取上一单元', () {
    final now = DateTime(2026, 11, 24);
    final second = LessonPath.byId('tiangan_wu_gui')!;
    final first = LessonPath.byId('tiangan_jia_ding')!;
    expect(
      lessonReviewKeys(
        lesson: second,
        completed: {first.id},
        cards: const {},
        now: now,
      ).toSet(),
      first.itemKeys.toSet(),
    );
    expect(
      lessonReviewKeys(
        lesson: first,
        completed: const {},
        cards: const {},
        now: now,
      ).toSet(),
      LessonPath.unitById('wuxing_shengke')!.itemKeys.toSet(),
    );
    expect(
      lessonReviewKeys(
        lesson: LessonPath.lessons.first,
        completed: const {},
        cards: const {},
        now: now,
      ),
      isEmpty,
    );
  });
}
