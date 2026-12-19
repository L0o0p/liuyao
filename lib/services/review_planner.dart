import '../data/knowledge_catalog.dart';
import '../models/srs_card.dart';
import 'local_store.dart';
import 'srs_scheduler.dart';
import 'storage_service.dart';
import 'study_ledger.dart';

/// 一次地图加载算出的复习切片与练习候选。
class ReviewPlan {
  /// 当前所有已到期的知识点（按逾期与易错度排好序）。
  final List<String> allDueKeys;

  /// 单次「温故」抽出的切片（最多 [ReviewPlanner.dueBatchSize] 条）。
  final List<String> dueBatchKeys;

  /// 久未打开「欢迎回归」抽出的轻量热身题（最多 [ReviewPlanner.warmupBatchSize] 条）。
  final List<String> warmupKeys;

  /// 没有到期卡时，供主动「练习」巩固的题目（最多 [ReviewPlanner.practiceBatchSize] 条）。
  final List<String> practiceKeys;

  const ReviewPlan({
    required this.allDueKeys,
    required this.dueBatchKeys,
    required this.warmupKeys,
    required this.practiceKeys,
  });

  int get totalDueCount => allDueKeys.length;

  bool get hasDue => allDueKeys.isNotEmpty;

  bool get canPractice => practiceKeys.isNotEmpty;
}

/// 复习定量切片与欢迎回归触发判定。
class ReviewPlanner {
  ReviewPlanner._();

  /// 单次「温故」最大题数。
  static const int dueBatchSize = 10;

  /// 久未打开热身题数。
  static const int warmupBatchSize = 5;

  /// 无到期时的自由巩固题数。
  static const int practiceBatchSize = 8;

  /// 触发欢迎回归软弹层的最少离开天数。
  static const int welcomeMinInactiveDays = 3;

  /// 触发欢迎回归软弹层的最少到期卡数。
  static const int welcomeMinDueCount = 5;

  /// 根据当前卡片集合生成切片计划。纯函数，便于单测。
  static ReviewPlan plan({
    required Map<String, SrsCard> cards,
    required DateTime now,
    List<String>? catalogOrder,
  }) {
    final catalog =
        catalogOrder ??
        [for (final item in KnowledgeCatalog.items) item.itemKey];
    final order = <String, int>{
      for (var i = 0; i < catalog.length; i++) catalog[i]: i,
    };

    final due = <String>[];
    final learned = <String>[];
    for (final key in catalog) {
      final card = cards[key];
      if (card == null) continue;
      learned.add(key);
      if (SrsScheduler.isDue(card, now)) {
        due.add(key);
      }
    }

    // 到期卡排序：答错回炉（learning）优先，其次到期时间越早越前，再按历史错题次数降序。
    due.sort((a, b) {
      final ca = cards[a]!;
      final cb = cards[b]!;
      if (ca.state != cb.state) {
        return ca.state == SrsState.learning ? -1 : 1;
      }
      final byDue = ca.dueAt.compareTo(cb.dueAt);
      if (byDue != 0) return byDue;
      final byLapses = cb.lapses.compareTo(ca.lapses);
      if (byLapses != 0) return byLapses;
      return (order[a] ?? 0).compareTo(order[b] ?? 0);
    });

    // 自由练习排序：历史错题多的优先，其次离下次到期更近的优先。
    learned.sort((a, b) {
      final ca = cards[a]!;
      final cb = cards[b]!;
      final byLapses = cb.lapses.compareTo(ca.lapses);
      if (byLapses != 0) return byLapses;
      final byDue = ca.dueAt.compareTo(cb.dueAt);
      if (byDue != 0) return byDue;
      return (order[a] ?? 0).compareTo(order[b] ?? 0);
    });

    return ReviewPlan(
      allDueKeys: List.unmodifiable(due),
      dueBatchKeys: List.unmodifiable(due.take(dueBatchSize)),
      warmupKeys: List.unmodifiable(due.take(warmupBatchSize)),
      practiceKeys: List.unmodifiable(learned.take(practiceBatchSize)),
    );
  }

  /// 是否应该弹出「欢迎回归」软弹层。
  /// 条件：今天还没学过、今天还没弹过、到期卡 ≥ 5、且距上次真实学习日 ≥ 3 天。
  static bool shouldShowWelcomeBack({
    required LedgerSnapshot ledger,
    required ReviewPlan plan,
    required DateTime now,
    required String? lastShownDay,
  }) {
    final todayStamp = StorageService.dayStamp(now);
    if (lastShownDay == todayStamp) return false;
    if (ledger.studiedToday) return false;
    if (plan.totalDueCount < welcomeMinDueCount) return false;

    final lastStudied = StudyLedger.latestStudiedDayBefore(ledger.days, now);
    if (lastStudied == null) return false;

    final local = now.toLocal();
    final today = DateTime(local.year, local.month, local.day);
    final gapDays = StudyLedger.calendarDaysBetween(lastStudied, today);
    return gapDays >= welcomeMinInactiveDays;
  }

  /// 读取本机上次弹出「欢迎回归」的日期（`YYYY-MM-DD`）。
  static Future<String?> loadWelcomeShownDay() async {
    final data = await LocalStore.instance.get(LocalStore.welcomeDailyKey);
    final raw = data?['date'];
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  /// 记录今天已经展示过「欢迎回归」（写本机键，不参与同步）。
  static Future<void> markWelcomeShown(DateTime now) async {
    await LocalStore.instance.writePlain(LocalStore.welcomeDailyKey, {
      'date': StorageService.dayStamp(now),
    });
  }
}
