import 'dart:math' as math;

import '../data/chapters.dart';
import '../data/lesson_path.dart';
import '../models/srs_card.dart';
import 'local_store.dart';
import 'storage_service.dart';
import 'sync/sync_engine.dart';

/// 铜钱经济与连胜保护参数。
class CoinEconomy {
  CoinEconomy._();

  /// 首次完成一课或单元测验。
  static const int lessonFirstReward = 10;

  /// 重练已完成过的旧课。
  static const int lessonReplayReward = 5;

  /// 单次会话全对额外奖励。
  static const int perfectBonus = 5;

  /// 首次完成整个单元的额外奖励。
  static const int unitBonus = 30;

  /// 首次完成整个阶段的额外奖励。
  static const int stageBonus = 100;

  /// 完成一组到期温故、回归热身或薄弱点练习。
  static const int reviewReward = 10;

  /// 无到期卡时主动自由练习。
  static const int practiceReward = 5;

  /// 连胜护身符（事前冻结）单价。
  static const int freezeCost = 50;

  /// 同时持有的连胜护身符上限。
  static const int maxFreezes = 2;

  /// 断签补救：每补一天消耗的铜钱。
  static const int repairCostPerDay = 100;

  /// 断签补救允许跨越的最大漏签天数（仅限最近 1~2 天）。
  static const int maxRepairGapDays = 2;

  /// 按已完成节点集合估算历史应得的基础与里程碑铜钱（用于旧版本迁移回填）。
  static int backfillCoinsForCompleted(Set<String> completedLessons) {
    if (completedLessons.isEmpty) return 0;
    var total = 0;
    for (final lesson in LessonPath.lessons) {
      if (completedLessons.contains(lesson.id)) {
        total += lessonFirstReward;
      }
    }
    for (final stage in ChapterStages.all) {
      final units = LessonPath.unitsOfStage(stage.id);
      if (units.isEmpty) continue;
      final completedUnits = units
          .where((u) => u.isCompleted(completedLessons))
          .length;
      if (completedUnits == units.length) {
        // 前面 n-1 个单元拿单元奖，最后一个单元升格为阶段奖（与实时结算规则一致）。
        total += (units.length - 1) * unitBonus + stageBonus;
      } else {
        total += completedUnits * unitBonus;
      }
    }
    return total;
  }
}

/// 某一天的打卡状态。
enum DayMark { none, studied, frozen }

/// 复习会话的入口类型，用于决定铜钱奖励。
enum ReviewSessionKind { due, warmup, weak, practice }

/// 钱包持久化记录（`economy:wallet`）。
class EconomyWallet {
  final int coins;
  final int freezes;
  final String? lastCheckedDay;
  final int updatedAt;

  const EconomyWallet({
    this.coins = 0,
    this.freezes = 0,
    this.lastCheckedDay,
    this.updatedAt = 0,
  });

  factory EconomyWallet.fromJson(Map<String, dynamic> json) {
    final rawCoins = json['coins'];
    final rawFreezes = json['freezes'];
    final coins = rawCoins is num ? math.max(0, rawCoins.toInt()) : 0;
    final freezes = rawFreezes is num
        ? rawFreezes.toInt().clamp(0, CoinEconomy.maxFreezes)
        : 0;
    final checked = json['lastCheckedDay'];
    return EconomyWallet(
      coins: coins,
      freezes: freezes,
      lastCheckedDay: checked is String && checked.isNotEmpty ? checked : null,
      updatedAt: LocalStore.updatedAtOf(json),
    );
  }

  Map<String, dynamic> toJson() => {
    'coins': coins,
    'freezes': freezes,
    if (lastCheckedDay != null) 'lastCheckedDay': lastCheckedDay,
    'updatedAt': updatedAt,
  };

  EconomyWallet copyWith({
    int? coins,
    int? freezes,
    String? lastCheckedDay,
    int? updatedAt,
  }) {
    return EconomyWallet(
      coins: coins ?? this.coins,
      freezes: (freezes ?? this.freezes).clamp(0, CoinEconomy.maxFreezes),
      lastCheckedDay: lastCheckedDay ?? this.lastCheckedDay,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// 断签补救报价：最近 1~2 天漏签且此前已有连胜时出现。
class StreakRepairOffer {
  /// 需要补签的日期（升序 `YYYY-MM-DD`，长度 1..2）。
  final List<String> missingDays;

  /// 断口之前紧邻的连胜天数。
  final int priorStreak;

  const StreakRepairOffer({
    required this.missingDays,
    required this.priorStreak,
  });

  int get daysCount => missingDays.length;

  int get cost => missingDays.length * CoinEconomy.repairCostPerDay;
}

/// 一次学习或复习结算后发放的铜钱与连胜变化。
class RewardGrant {
  final int baseCoins;
  final int perfectBonus;
  final int milestoneBonus;
  final int streakBefore;
  final int streakAfter;
  final int balanceAfter;

  const RewardGrant({
    required this.baseCoins,
    required this.perfectBonus,
    required this.milestoneBonus,
    required this.streakBefore,
    required this.streakAfter,
    required this.balanceAfter,
  });

  int get totalCoins => baseCoins + perfectBonus + milestoneBonus;

  bool get streakExtended => streakAfter > streakBefore;
}

/// 账本快照：供顶栏、连胜面板、欢迎回归弹层只读消费。
class LedgerSnapshot {
  final int coins;
  final int freezes;

  /// `YYYY-MM-DD` -> `studied` 或 `frozen`。
  final Map<String, DayMark> days;

  final int currentStreak;
  final int longestStreak;
  final bool studiedToday;
  final StreakRepairOffer? repairOffer;

  /// 本次加载过程中自动消耗了几个护身符（用于首次进入地图时弹轻提示）。
  final int autoUsedFreezes;

  const LedgerSnapshot({
    required this.coins,
    required this.freezes,
    required this.days,
    required this.currentStreak,
    required this.longestStreak,
    required this.studiedToday,
    required this.repairOffer,
    this.autoUsedFreezes = 0,
  });

  bool get canBuyFreeze =>
      freezes < CoinEconomy.maxFreezes && coins >= CoinEconomy.freezeCost;

  bool get freezeFull => freezes >= CoinEconomy.maxFreezes;

  DayMark markOf(DateTime date) =>
      days[StorageService.dayStamp(date)] ?? DayMark.none;
}

/// 购买护身符或补救连胜的操作结果。
class LedgerActionResult {
  final bool ok;
  final String message;
  final LedgerSnapshot snapshot;

  const LedgerActionResult({
    required this.ok,
    required this.message,
    required this.snapshot,
  });
}

/// 连胜打卡与铜钱收支账本。
class StudyLedger {
  StudyLedger._();

  static String dayKey(String dayStamp) => '${LocalStore.dayPrefix}$dayStamp';

  /// 解析 `YYYY-MM-DD` 为本地零点日期，格式非法返回 null。
  static DateTime? parseDayStamp(String stamp) {
    final parts = stamp.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return DateTime(y, m, d);
  }

  static DateTime _dateOnly(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime _shiftDays(DateTime day, int delta) =>
      DateTime(day.year, day.month, day.day + delta);

  /// 两个本地日历日之间相差的天数（`to - from`）。
  static int calendarDaysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  /// 纯函数计算当前连胜：`frozen` 只起桥接不断签的作用，连胜数字只统计连续链上的 `studied` 天数。
  static int computeCurrentStreak(Map<String, DayMark> days, DateTime now) {
    final today = _dateOnly(now);
    final todayStamp = StorageService.dayStamp(today);
    final todayMark = days[todayStamp] ?? DayMark.none;
    var cursor = todayMark != DayMark.none ? today : _shiftDays(today, -1);
    return _streakEndingAt(days, cursor);
  }

  static int _streakEndingAt(Map<String, DayMark> days, DateTime endDay) {
    var cursor = endDay;
    var studiedCount = 0;
    while (true) {
      final mark = days[StorageService.dayStamp(cursor)] ?? DayMark.none;
      if (mark == DayMark.none) break;
      if (mark == DayMark.studied) studiedCount++;
      cursor = _shiftDays(cursor, -1);
    }
    return studiedCount;
  }

  /// 纯函数计算历史最长连胜。
  static int computeLongestStreak(Map<String, DayMark> days) {
    final dates = <DateTime>[];
    for (final entry in days.entries) {
      if (entry.value == DayMark.none) continue;
      final parsed = parseDayStamp(entry.key);
      if (parsed != null) dates.add(parsed);
    }
    if (dates.isEmpty) return 0;
    dates.sort();

    var best = 0;
    var current = 0;
    DateTime? prev;
    for (final date in dates) {
      if (prev != null && calendarDaysBetween(prev, date) > 1) {
        current = 0;
      }
      final mark = days[StorageService.dayStamp(date)] ?? DayMark.none;
      if (mark == DayMark.studied) {
        current++;
        if (current > best) best = current;
      }
      prev = date;
    }
    return best;
  }

  /// 纯函数计算是否存在可抢救的断签（检查昨天往前最多 2 天的连续空缺）。
  static StreakRepairOffer? computeRepairOffer(
    Map<String, DayMark> days,
    DateTime now,
  ) {
    final today = _dateOnly(now);
    final yesterday = _shiftDays(today, -1);
    final missing = <DateTime>[];
    var cursor = yesterday;
    while (missing.length <= CoinEconomy.maxRepairGapDays) {
      final mark = days[StorageService.dayStamp(cursor)] ?? DayMark.none;
      if (mark != DayMark.none) break;
      missing.add(cursor);
      cursor = _shiftDays(cursor, -1);
    }
    if (missing.isEmpty || missing.length > CoinEconomy.maxRepairGapDays) {
      return null;
    }
    final priorStreak = _streakEndingAt(days, cursor);
    if (priorStreak <= 0) return null;

    final ordered = missing.reversed.map(StorageService.dayStamp).toList();
    return StreakRepairOffer(missingDays: ordered, priorStreak: priorStreak);
  }

  /// 最近一次真实学习日（不含今天，仅看 `studied`）。供欢迎回归弹层判断离开天数。
  static DateTime? latestStudiedDayBefore(
    Map<String, DayMark> days,
    DateTime now,
  ) {
    final today = _dateOnly(now);
    DateTime? latest;
    for (final entry in days.entries) {
      if (entry.value != DayMark.studied) continue;
      final date = parseDayStamp(entry.key);
      if (date == null || !date.isBefore(today)) continue;
      if (latest == null || date.isAfter(latest)) {
        latest = date;
      }
    }
    return latest;
  }

  /// 读取账本快照。`settle` 为真时会自动结算漏签日的护身符抵扣。
  static Future<LedgerSnapshot> load({
    DateTime? now,
    bool settle = true,
    Iterable<SrsCard>? fallbackCards,
  }) async {
    final clock = now ?? DateTime.now();
    final today = _dateOnly(clock);
    final todayStamp = StorageService.dayStamp(today);

    final days = await _loadDays(today: today, fallbackCards: fallbackCards);
    var wallet = await _loadWallet();
    var autoUsed = 0;

    if (settle && wallet.lastCheckedDay != todayStamp) {
      final settled = await _settleFreezes(
        days: days,
        wallet: wallet,
        today: today,
        nowMs: clock.millisecondsSinceEpoch,
      );
      wallet = settled.wallet;
      autoUsed = settled.usedFreezes;
    }

    return _buildSnapshot(
      wallet: wallet,
      days: days,
      now: clock,
      autoUsedFreezes: autoUsed,
    );
  }

  static LedgerSnapshot _buildSnapshot({
    required EconomyWallet wallet,
    required Map<String, DayMark> days,
    required DateTime now,
    int autoUsedFreezes = 0,
  }) {
    final todayStamp = StorageService.dayStamp(now);
    final current = computeCurrentStreak(days, now);
    final longest = math.max(current, computeLongestStreak(days));
    return LedgerSnapshot(
      coins: wallet.coins,
      freezes: wallet.freezes,
      days: Map.unmodifiable(days),
      currentStreak: current,
      longestStreak: longest,
      studiedToday: days[todayStamp] == DayMark.studied,
      repairOffer: computeRepairOffer(days, now),
      autoUsedFreezes: autoUsedFreezes,
    );
  }

  static Future<({EconomyWallet wallet, int usedFreezes})> _settleFreezes({
    required Map<String, DayMark> days,
    required EconomyWallet wallet,
    required DateTime today,
    required int nowMs,
  }) async {
    final todayStamp = StorageService.dayStamp(today);
    var used = 0;

    if (wallet.freezes > 0) {
      // 找今天之前最近的一个有效日（studied 或 frozen）。
      DateTime? lastActive;
      for (final entry in days.entries) {
        if (entry.value == DayMark.none) continue;
        final date = parseDayStamp(entry.key);
        if (date == null || !date.isBefore(today)) continue;
        if (lastActive == null || date.isAfter(lastActive)) {
          lastActive = date;
        }
      }

      if (lastActive != null && _streakEndingAt(days, lastActive) > 0) {
        final gap = <DateTime>[];
        var d = _shiftDays(lastActive, 1);
        while (d.isBefore(today)) {
          gap.add(d);
          d = _shiftDays(d, 1);
        }
        // 只在护身符能直接保住连胜、或抵扣后剩余缺口仍可补救时才消耗，避免久未登录白白浪费护身符。
        if (gap.isNotEmpty &&
            gap.length <= wallet.freezes + CoinEconomy.maxRepairGapDays) {
          used = math.min(wallet.freezes, gap.length);
          for (var i = 0; i < used; i++) {
            final stamp = StorageService.dayStamp(gap[i]);
            days[stamp] = DayMark.frozen;
            await LocalStore.instance.put(dayKey(stamp), {
              'studied': false,
              'frozen': true,
              'updatedAt': nowMs,
            });
          }
        }
      }
    }

    final nextWallet = wallet.copyWith(
      freezes: wallet.freezes - used,
      lastCheckedDay: todayStamp,
      updatedAt: nowMs,
    );
    // 只有真正消耗了护身符或钱包原本就存在时才写同步盘，避免全新空库凭空多出待同步项。
    final existingWallet = await LocalStore.instance.get(LocalStore.walletKey);
    if (used > 0 ||
        (existingWallet != null && !LocalStore.isDeleted(existingWallet))) {
      await LocalStore.instance.put(LocalStore.walletKey, nextWallet.toJson());
    }
    if (used > 0) {
      SyncEngine.dataVersion.value++;
    }
    return (wallet: nextWallet, usedFreezes: used);
  }

  /// 完成一课或单元测验后记今日打卡并发放铜钱。
  static Future<RewardGrant> recordLessonCompletion({
    required bool wasAlreadyCompleted,
    required bool unitJustCompleted,
    required bool stageJustCompleted,
    required int answered,
    required int correct,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.now();
    final base = wasAlreadyCompleted
        ? CoinEconomy.lessonReplayReward
        : CoinEconomy.lessonFirstReward;
    final perfect =
        (!wasAlreadyCompleted && answered > 0 && correct >= answered)
        ? CoinEconomy.perfectBonus
        : 0;
    final milestone = stageJustCompleted
        ? CoinEconomy.stageBonus
        : (unitJustCompleted ? CoinEconomy.unitBonus : 0);

    return _grantStudyReward(
      baseCoins: base,
      perfectBonus: perfect,
      milestoneBonus: milestone,
      now: clock,
    );
  }

  /// 完成一组复习/热身/练习后记今日打卡并发放铜钱。
  static Future<RewardGrant> recordReviewCompletion({
    required ReviewSessionKind kind,
    required int answered,
    required int correct,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.now();
    final base = switch (kind) {
      ReviewSessionKind.due ||
      ReviewSessionKind.warmup ||
      ReviewSessionKind.weak => CoinEconomy.reviewReward,
      ReviewSessionKind.practice => CoinEconomy.practiceReward,
    };
    final perfect = (answered > 0 && correct >= answered)
        ? CoinEconomy.perfectBonus
        : 0;

    return _grantStudyReward(
      baseCoins: base,
      perfectBonus: perfect,
      milestoneBonus: 0,
      now: clock,
    );
  }

  static Future<RewardGrant> _grantStudyReward({
    required int baseCoins,
    required int perfectBonus,
    required int milestoneBonus,
    required DateTime now,
  }) async {
    final before = await load(now: now, settle: true);
    final nowMs = now.millisecondsSinceEpoch;
    final todayStamp = StorageService.dayStamp(now);

    await LocalStore.instance.put(dayKey(todayStamp), {
      'studied': true,
      'frozen': false,
      'updatedAt': nowMs,
    });

    final added = baseCoins + perfectBonus + milestoneBonus;
    final wallet = await _loadWallet();
    final nextWallet = wallet.copyWith(
      coins: wallet.coins + added,
      lastCheckedDay: todayStamp,
      updatedAt: nowMs,
    );
    await LocalStore.instance.put(LocalStore.walletKey, nextWallet.toJson());

    final daysAfter = Map<String, DayMark>.from(before.days)
      ..[todayStamp] = DayMark.studied;
    final streakAfter = computeCurrentStreak(daysAfter, now);
    SyncEngine.dataVersion.value++;

    return RewardGrant(
      baseCoins: baseCoins,
      perfectBonus: perfectBonus,
      milestoneBonus: milestoneBonus,
      streakBefore: before.currentStreak,
      streakAfter: streakAfter,
      balanceAfter: nextWallet.coins,
    );
  }

  /// 花费铜钱购买 1 个连胜护身符。
  static Future<LedgerActionResult> buyFreeze({DateTime? now}) async {
    final clock = now ?? DateTime.now();
    final current = await load(now: clock, settle: true);
    if (current.freezes >= CoinEconomy.maxFreezes) {
      return LedgerActionResult(
        ok: false,
        message: '护身符已满（最多备 ${CoinEconomy.maxFreezes} 个）',
        snapshot: current,
      );
    }
    if (current.coins < CoinEconomy.freezeCost) {
      return LedgerActionResult(
        ok: false,
        message: '铜钱不足，还需要 ${CoinEconomy.freezeCost - current.coins} 铜钱',
        snapshot: current,
      );
    }

    final nowMs = clock.millisecondsSinceEpoch;
    final wallet = await _loadWallet();
    final nextWallet = wallet.copyWith(
      coins: wallet.coins - CoinEconomy.freezeCost,
      freezes: wallet.freezes + 1,
      updatedAt: nowMs,
    );
    await LocalStore.instance.put(LocalStore.walletKey, nextWallet.toJson());
    SyncEngine.dataVersion.value++;

    final updated = _buildSnapshot(
      wallet: nextWallet,
      days: Map<String, DayMark>.from(current.days),
      now: clock,
    );
    return LedgerActionResult(
      ok: true,
      message: '已备好 1 个连胜护身符',
      snapshot: updated,
    );
  }

  /// 花费铜钱补救最近断掉的 1~2 天连胜。
  static Future<LedgerActionResult> repairStreak({DateTime? now}) async {
    final clock = now ?? DateTime.now();
    final current = await load(now: clock, settle: true);
    final offer = current.repairOffer;
    if (offer == null) {
      return LedgerActionResult(
        ok: false,
        message: '当前没有需要补救的连胜',
        snapshot: current,
      );
    }
    if (current.coins < offer.cost) {
      return LedgerActionResult(
        ok: false,
        message: '铜钱不足，还需要 ${offer.cost - current.coins} 铜钱',
        snapshot: current,
      );
    }

    final nowMs = clock.millisecondsSinceEpoch;
    final nextDays = Map<String, DayMark>.from(current.days);
    for (final stamp in offer.missingDays) {
      nextDays[stamp] = DayMark.frozen;
      await LocalStore.instance.put(dayKey(stamp), {
        'studied': false,
        'frozen': true,
        'updatedAt': nowMs,
      });
    }

    final wallet = await _loadWallet();
    final nextWallet = wallet.copyWith(
      coins: wallet.coins - offer.cost,
      updatedAt: nowMs,
    );
    await LocalStore.instance.put(LocalStore.walletKey, nextWallet.toJson());
    SyncEngine.dataVersion.value++;

    final updated = _buildSnapshot(
      wallet: nextWallet,
      days: nextDays,
      now: clock,
    );
    return LedgerActionResult(
      ok: true,
      message: '连胜已接回，当前 ${updated.currentStreak} 天！',
      snapshot: updated,
    );
  }

  static Future<EconomyWallet> _loadWallet() async {
    final raw = await LocalStore.instance.get(LocalStore.walletKey);
    if (raw == null || LocalStore.isDeleted(raw)) {
      return const EconomyWallet();
    }
    return EconomyWallet.fromJson(raw);
  }

  static Future<Map<String, DayMark>> _loadDays({
    required DateTime today,
    Iterable<SrsCard>? fallbackCards,
  }) async {
    final result = <String, DayMark>{};
    final keys = await LocalStore.instance.keysWithPrefix(LocalStore.dayPrefix);
    for (final key in keys) {
      final data = await LocalStore.instance.get(key);
      if (data == null || LocalStore.isDeleted(data)) continue;
      final stamp = key.substring(LocalStore.dayPrefix.length);
      if (parseDayStamp(stamp) == null) continue;
      if (data['studied'] == true) {
        result[stamp] = DayMark.studied;
      } else if (data['frozen'] == true) {
        result[stamp] = DayMark.frozen;
      }
    }

    // 兼容兜底：仅对今天之前的历史卡片复习日回填，当天必须等整课/整组真正完成才算今日打卡。
    final cards = fallbackCards ?? (await StorageService.loadCards()).values;
    final minValidDate = DateTime(2020, 1, 1);
    for (final card in cards) {
      final reviewed = card.lastReviewedAt?.toLocal();
      if (reviewed == null || reviewed.isBefore(minValidDate)) continue;
      final reviewedDay = DateTime(reviewed.year, reviewed.month, reviewed.day);
      if (!reviewedDay.isBefore(today)) continue;
      result[StorageService.dayStamp(reviewedDay)] = DayMark.studied;
    }
    return result;
  }
}
