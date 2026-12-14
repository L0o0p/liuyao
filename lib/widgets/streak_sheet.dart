import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sfx_service.dart';
import '../services/storage_service.dart';
import '../services/study_ledger.dart';
import '../services/sync/sync_engine.dart';
import '../theme/app_theme.dart';
import 'copper_coin.dart';
import 'tactile.dart';

/// 打开连胜打卡日历、断签补救与连胜护身符底部面板。
Future<void> showStreakSheet(
  BuildContext context, {
  LedgerSnapshot? initial,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => StreakSheet(initial: initial),
  );
}

class StreakSheet extends StatefulWidget {
  final LedgerSnapshot? initial;

  const StreakSheet({super.key, this.initial});

  @override
  State<StreakSheet> createState() => _StreakSheetState();
}

class _StreakSheetState extends State<StreakSheet> {
  static const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  LedgerSnapshot? _snapshot;
  late DateTime _displayedMonth;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.initial;
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
    SyncEngine.dataVersion.addListener(_handleDataVersionChanged);
    _reload(preserveSyntheticInitial: widget.initial != null);
  }

  @override
  void dispose() {
    SyncEngine.dataVersion.removeListener(_handleDataVersionChanged);
    super.dispose();
  }

  void _handleDataVersionChanged() {
    if (_busy) return;
    _reload();
  }

  Future<void> _reload({bool preserveSyntheticInitial = false}) async {
    final loaded = await StudyLedger.load();
    if (!mounted) return;
    if (preserveSyntheticInitial &&
        loaded.coins == 0 &&
        loaded.freezes == 0 &&
        loaded.days.isEmpty &&
        _snapshot != null) {
      return;
    }
    setState(() {
      _snapshot = loaded;
    });
  }

  Future<void> _handleRepairStreak() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      HapticFeedback.mediumImpact();
      final result = await StudyLedger.repairStreak();
      if (!mounted) return;
      if (result.ok) {
        SfxService.instance.playCoin(rate: 1.06);
      }
      setState(() {
        _snapshot = result.snapshot;
      });
      showAppToast(context, result.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _handleBuyFreeze() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      HapticFeedback.mediumImpact();
      final result = await StudyLedger.buyFreeze();
      if (!mounted) return;
      if (result.ok) {
        SfxService.instance.playCoin(rate: 1.06);
      }
      setState(() {
        _snapshot = result.snapshot;
      });
      showAppToast(context, result.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _shiftMonth(int delta) {
    final target = DateTime(_displayedMonth.year, _displayedMonth.month + delta);
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    if (target.isAfter(currentMonth)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _displayedMonth = target;
    });
  }

  @override
  Widget build(BuildContext context) {
    const borderSide = BorderSide(color: AppColors.border, width: 2);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    final snapshot = _snapshot;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.page,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: borderSide,
            left: borderSide,
            right: borderSide,
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 6),
              if (snapshot == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SummaryHeader(snapshot: snapshot),
                        if (snapshot.repairOffer != null) ...[
                          const SizedBox(height: 14),
                          _RepairOfferCard(
                            offer: snapshot.repairOffer!,
                            busy: _busy,
                            onRepair: _handleRepairStreak,
                          ),
                        ],
                        const SizedBox(height: 14),
                        _CalendarCard(
                          snapshot: snapshot,
                          displayedMonth: _displayedMonth,
                          weekdays: _weekdays,
                          onPrevMonth: () => _shiftMonth(-1),
                          onNextMonth: () => _shiftMonth(1),
                        ),
                        const SizedBox(height: 14),
                        _FreezeCard(
                          snapshot: snapshot,
                          busy: _busy,
                          onBuyFreeze: _handleBuyFreeze,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  final LedgerSnapshot snapshot;

  const _SummaryHeader({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasStreak = snapshot.currentStreak > 0 || snapshot.studiedToday;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: hasStreak ? AppColors.learningBg : AppColors.unseenBg,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border, width: 2),
            boxShadow: [
              BoxShadow(
                color: AppColors.border.withValues(alpha: 0.2),
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            Icons.local_fire_department,
            size: 26,
            color: hasStreak ? AppColors.mapOrange : scheme.outline,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${snapshot.currentStreak} 天连胜',
                    style: textTheme.headlineMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  Pill(
                    label: '最长 ${snapshot.longestStreak} 天',
                    background: scheme.surfaceContainer,
                    foreground: scheme.onSurfaceVariant,
                    border: AppColors.border.withValues(alpha: 0.35),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                snapshot.studiedToday
                    ? '今日已打卡，继续保持！'
                    : '今天完成一课或一组温故即可续上连胜',
                style: textTheme.bodySmall?.copyWith(
                  color: snapshot.studiedToday
                      ? AppColors.masteredText
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: ShapeDecoration(
            color: AppColors.card,
            shape: const StadiumBorder(
              side: BorderSide(color: AppColors.border, width: 2),
            ),
            shadows: [
              BoxShadow(
                color: AppColors.border.withValues(alpha: 0.22),
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CopperCoinIcon(size: 18),
              const SizedBox(width: 6),
              Text(
                '${snapshot.coins}',
                style: textTheme.labelLarge?.copyWith(color: scheme.primary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RepairOfferCard extends StatelessWidget {
  final StreakRepairOffer offer;
  final bool busy;
  final VoidCallback onRepair;

  const _RepairOfferCard({
    required this.offer,
    required this.busy,
    required this.onRepair,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return TactileCard(
      color: AppColors.learningBg,
      borderColor: AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_fire_department,
                size: 22,
                color: AppColors.mapOrange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '连胜断了 ${offer.daysCount} 天！此前已坚持 ${offer.priorStreak} 天',
                  style: textTheme.titleMedium?.copyWith(color: scheme.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '花费 ${offer.cost} 铜钱即可补齐漏签的 ${offer.daysCount} 天，立刻接回连胜记录。',
            style: textTheme.bodySmall?.copyWith(color: AppColors.learningText),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TactileButton(
              label: '花 ${offer.cost} 铜钱补回连胜',
              icon: Icons.restore,
              onPressed: busy ? null : onRepair,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  final LedgerSnapshot snapshot;
  final DateTime displayedMonth;
  final List<String> weekdays;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  const _CalendarCard({
    required this.snapshot,
    required this.displayedMonth,
    required this.weekdays,
    required this.onPrevMonth,
    required this.onNextMonth,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final currentMonth = DateTime(now.year, now.month);
    final canGoForward = displayedMonth.isBefore(currentMonth);

    final firstDay = DateTime(displayedMonth.year, displayedMonth.month, 1);
    final daysInMonth =
        DateTime(displayedMonth.year, displayedMonth.month + 1, 0).day;
    final leadingEmpty = firstDay.weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final water = WuXingColors.byName['水']!;

    return TactileCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _MonthArrowButton(
                icon: Icons.chevron_left,
                tooltip: '上个月',
                onTap: onPrevMonth,
              ),
              Expanded(
                child: Text(
                  '${displayedMonth.year} 年 ${displayedMonth.month} 月',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(color: scheme.primary),
                ),
              ),
              _MonthArrowButton(
                icon: Icons.chevron_right,
                tooltip: '下个月',
                onTap: canGoForward ? onNextMonth : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < rowCount; row++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _buildCell(
                        context: context,
                        cellIndex: row * 7 + col,
                        leadingEmpty: leadingEmpty,
                        daysInMonth: daysInMonth,
                        today: today,
                        water: water,
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              const _LegendItem(
                fill: AppColors.cheese,
                borderColor: AppColors.border,
                label: '已打卡',
              ),
              _LegendItem(
                fill: water.background,
                borderColor: water.foreground.withValues(alpha: 0.55),
                label: '护身符保护',
              ),
              const _LegendItem(
                fill: Colors.transparent,
                borderColor: AppColors.mapOrange,
                label: '今日',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCell({
    required BuildContext context,
    required int cellIndex,
    required int leadingEmpty,
    required int daysInMonth,
    required DateTime today,
    required WuXingColors water,
  }) {
    final day = cellIndex - leadingEmpty + 1;
    if (day < 1 || day > daysInMonth) {
      return const SizedBox(height: 36);
    }

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final date = DateTime(displayedMonth.year, displayedMonth.month, day);
    final stamp = StorageService.dayStamp(date);
    final mark = snapshot.days[stamp] ?? DayMark.none;
    final isToday = date == today;
    final isFuture = date.isAfter(today);

    Color fill = Colors.transparent;
    BoxBorder? border;
    Color textColor = isFuture
        ? scheme.outline.withValues(alpha: 0.45)
        : scheme.onSurfaceVariant;
    List<BoxShadow>? shadows;
    FontWeight fontWeight = FontWeight.w600;

    switch (mark) {
      case DayMark.studied:
        fill = AppColors.cheese;
        border = Border.all(
          color: isToday ? AppColors.mapOrange : AppColors.border,
          width: 2,
        );
        textColor = scheme.primary;
        fontWeight = FontWeight.w800;
        shadows = [
          BoxShadow(
            color: AppColors.border.withValues(alpha: 0.22),
            offset: const Offset(0, 1.5),
          ),
        ];
      case DayMark.frozen:
        fill = water.background;
        border = Border.all(
          color: isToday
              ? AppColors.mapOrange
              : water.foreground.withValues(alpha: 0.55),
          width: 2,
        );
        textColor = water.foreground;
        fontWeight = FontWeight.w800;
        shadows = [
          BoxShadow(
            color: water.foreground.withValues(alpha: 0.16),
            offset: const Offset(0, 1.5),
          ),
        ];
      case DayMark.none:
        if (isToday) {
          fill = AppColors.learningBg.withValues(alpha: 0.65);
          border = Border.all(color: AppColors.mapOrange, width: 2);
          textColor = scheme.primary;
          fontWeight = FontWeight.w800;
        }
    }

    return SizedBox(
      height: 36,
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: border,
            boxShadow: shadows,
          ),
          child: Text(
            '$day',
            style: textTheme.labelMedium?.copyWith(
              color: textColor,
              fontWeight: fontWeight,
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _MonthArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: enabled ? 1 : 0.35,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: Icon(icon, size: 20, color: scheme.primary),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color fill;
  final Color borderColor;
  final String label;

  const _LegendItem({
    required this.fill,
    required this.borderColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _FreezeCard extends StatelessWidget {
  final LedgerSnapshot snapshot;
  final bool busy;
  final VoidCallback onBuyFreeze;

  const _FreezeCard({
    required this.snapshot,
    required this.busy,
    required this.onBuyFreeze,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final water = WuXingColors.byName['水']!;
    final hasFreeze = snapshot.freezes > 0;

    return TactileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: water.background,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: water.foreground.withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  hasFreeze ? Icons.shield : Icons.shield_outlined,
                  size: 19,
                  color: water.foreground,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '连胜护身符',
                  style: textTheme.titleMedium?.copyWith(color: scheme.primary),
                ),
              ),
              Pill(
                label: '已备 ${snapshot.freezes}/${CoinEconomy.maxFreezes}',
                icon: hasFreeze ? Icons.shield : Icons.shield_outlined,
                background: water.background,
                foreground: water.foreground,
                border: water.foreground.withValues(alpha: 0.35),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '某天忙忘了，次日会自动消耗 1 个护住连胜（最多备 ${CoinEconomy.maxFreezes} 个）。',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: snapshot.freezeFull
                ? const TactileButton(
                    label: '已备满',
                    icon: Icons.shield,
                    style: TactileButtonStyle.secondary,
                    onPressed: null,
                  )
                : TactileButton(
                    label: '${CoinEconomy.freezeCost} 铜钱备一个',
                    icon: Icons.shield_outlined,
                    onPressed: busy ? null : onBuyFreeze,
                  ),
          ),
        ],
      ),
    );
  }
}
