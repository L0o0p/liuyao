import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/services/review_planner.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:liuyao/services/study_ledger.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.initialize();
  });

  test('反复复习同一批卡也不会覆盖历史打卡日，连胜持续累加', () async {
    final day1 = DateTime(2026, 12, 10, 20);
    final day2 = DateTime(2026, 12, 11, 20);
    final day3 = DateTime(2026, 12, 12, 20);

    final g1 = await StudyLedger.recordLessonCompletion(
      wasAlreadyCompleted: false,
      unitJustCompleted: false,
      stageJustCompleted: false,
      answered: 10,
      correct: 10,
      now: day1,
    );
    expect(g1.baseCoins, CoinEconomy.lessonFirstReward);
    expect(g1.perfectBonus, CoinEconomy.perfectBonus);
    expect(g1.streakAfter, 1);

    final g2 = await StudyLedger.recordReviewCompletion(
      kind: ReviewSessionKind.due,
      answered: 8,
      correct: 7,
      now: day2,
    );
    expect(g2.totalCoins, CoinEconomy.reviewReward);
    expect(g2.streakAfter, 2);

    final g3 = await StudyLedger.recordReviewCompletion(
      kind: ReviewSessionKind.practice,
      answered: 8,
      correct: 8,
      now: day3,
    );
    expect(g3.totalCoins, CoinEconomy.practiceReward + CoinEconomy.perfectBonus);
    expect(g3.streakAfter, 3);
    expect(g3.balanceAfter, 15 + 10 + 10);
  });

  test('购买护身符后，漏签一天会自动抵扣并保住连胜，不虚增连胜天数', () async {
    final mon = DateTime(2026, 12, 7, 19);
    final tue = DateTime(2026, 12, 8, 19);
    final thuMorning = DateTime(2026, 12, 10, 9);

    // 先准备足够铜钱。
    await StudyLedger.recordLessonCompletion(
      wasAlreadyCompleted: false,
      unitJustCompleted: true,
      stageJustCompleted: false,
      answered: 10,
      correct: 10,
      now: mon,
    );
    await StudyLedger.recordLessonCompletion(
      wasAlreadyCompleted: false,
      unitJustCompleted: false,
      stageJustCompleted: false,
      answered: 10,
      correct: 10,
      now: tue,
    );

    final bought = await StudyLedger.buyFreeze(now: tue);
    expect(bought.ok, isTrue);
    expect(bought.snapshot.freezes, 1);
    expect(bought.snapshot.currentStreak, 2);

    // 周三漏签，周四早上打开：自动消耗 1 个护身符桥接周三，连胜保持 2 天。
    final settled = await StudyLedger.load(now: thuMorning);
    expect(settled.autoUsedFreezes, 1);
    expect(settled.freezes, 0);
    expect(settled.currentStreak, 2);
    expect(settled.days['2026-12-09'], DayMark.frozen);
    expect(settled.repairOffer, isNull);
  });

  test('无护身符漏签 1 天可花 100 铜钱补救，即便当天先学习赚够铜钱后仍可补救昨日', () async {
    final mon = DateTime(2026, 12, 7, 19);
    final tue = DateTime(2026, 12, 8, 19);
    final thu = DateTime(2026, 12, 10, 20);

    await StudyLedger.recordLessonCompletion(
      wasAlreadyCompleted: false,
      unitJustCompleted: false,
      stageJustCompleted: true,
      answered: 10,
      correct: 8,
      now: mon,
    );
    await StudyLedger.recordReviewCompletion(
      kind: ReviewSessionKind.due,
      answered: 5,
      correct: 4,
      now: tue,
    );

    // 周三漏签，周四查看：当前连胜断成 0，出现 1 天补救报价。
    final broken = await StudyLedger.load(now: thu);
    expect(broken.currentStreak, 0);
    expect(broken.repairOffer, isNotNull);
    expect(broken.repairOffer!.missingDays, ['2026-12-09']);
    expect(broken.repairOffer!.priorStreak, 2);
    expect(broken.repairOffer!.cost, 100);

    // 周四先完成一课打卡（连胜暂时为 1），昨日断口依然可补救。
    await StudyLedger.recordReviewCompletion(
      kind: ReviewSessionKind.due,
      answered: 5,
      correct: 5,
      now: thu,
    );
    final afterTodayStudy = await StudyLedger.load(now: thu);
    expect(afterTodayStudy.currentStreak, 1);
    expect(afterTodayStudy.repairOffer, isNotNull);

    final repaired = await StudyLedger.repairStreak(now: thu);
    expect(repaired.ok, isTrue);
    expect(repaired.snapshot.currentStreak, 3);
    expect(repaired.snapshot.repairOffer, isNull);
  });

  test('版本 5 升级到版本 6 时自动回填历史打卡日和已完成课程铜钱', () async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    SharedPreferences.setMockInitialValues({
      'schema_version': 5,
      'lesson:wuxing_sheng': jsonEncode({
        'completedAt': yesterday.millisecondsSinceEpoch,
        'updatedAt': yesterday.millisecondsSinceEpoch,
      }),
    });

    await StorageService.initialize();
    final snapshot = await StudyLedger.load();
    expect(snapshot.currentStreak, 1);
    expect(snapshot.coins, CoinEconomy.lessonFirstReward);
  });

  test('ReviewPlanner 定量切片与欢迎回归判定', () {
    final now = DateTime(2026, 12, 14, 10);
    final catalog = [for (var i = 0; i < 15; i++) 'demo:$i'];
    final cards = <String, SrsCard>{
      for (var i = 0; i < 12; i++)
        'demo:$i': SrsCard(
          itemKey: 'demo:$i',
          state: i == 5 ? SrsState.learning : SrsState.review,
          dueAt: now.subtract(Duration(hours: 12 - i)),
          intervalDays: 1,
          lapses: i == 3 ? 4 : 0,
        ),
      for (var i = 12; i < 15; i++)
        'demo:$i': SrsCard(
          itemKey: 'demo:$i',
          state: SrsState.review,
          dueAt: now.add(const Duration(days: 2)),
          intervalDays: 2,
        ),
    };

    final plan = ReviewPlanner.plan(
      cards: cards,
      now: now,
      catalogOrder: catalog,
    );
    expect(plan.totalDueCount, 12);
    expect(plan.dueBatchKeys.length, ReviewPlanner.dueBatchSize);
    expect(plan.warmupKeys.length, ReviewPlanner.warmupBatchSize);
    // learning 状态排在最前。
    expect(plan.dueBatchKeys.first, 'demo:5');

    final inactiveLedger = LedgerSnapshot(
      coins: 0,
      freezes: 0,
      days: const {'2026-12-10': DayMark.studied},
      currentStreak: 0,
      longestStreak: 1,
      studiedToday: false,
      repairOffer: null,
    );
    expect(
      ReviewPlanner.shouldShowWelcomeBack(
        ledger: inactiveLedger,
        plan: plan,
        now: now,
        lastShownDay: null,
      ),
      isTrue,
    );
    // 当天已弹过则不再弹。
    expect(
      ReviewPlanner.shouldShowWelcomeBack(
        ledger: inactiveLedger,
        plan: plan,
        now: now,
        lastShownDay: '2026-12-14',
      ),
      isFalse,
    );
    // 昨天刚学过不弹。
    final activeLedger = LedgerSnapshot(
      coins: 0,
      freezes: 0,
      days: const {'2026-12-13': DayMark.studied},
      currentStreak: 1,
      longestStreak: 1,
      studiedToday: false,
      repairOffer: null,
    );
    expect(
      ReviewPlanner.shouldShowWelcomeBack(
        ledger: activeLedger,
        plan: plan,
        now: now,
        lastShownDay: null,
      ),
      isFalse,
    );
  });
}
