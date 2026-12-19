import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sfx_service.dart';
import '../services/storage_service.dart';
import '../services/study_ledger.dart';
import '../theme/app_theme.dart';
import '../widgets/celebration_effects.dart';
import '../widgets/coinny.dart';
import '../widgets/tactile.dart';

/// 每日首次打卡把连胜推进 +1 后，在结算页之后单独呈现的全屏连胜庆祝页。
class StreakCelebrationScreen extends StatefulWidget {
  final RewardGrant grant;
  final Map<String, DayMark>? days;
  final DateTime? now;

  const StreakCelebrationScreen({
    super.key,
    required this.grant,
    this.days,
    this.now,
  });

  @override
  State<StreakCelebrationScreen> createState() =>
      _StreakCelebrationScreenState();
}

class _StreakCelebrationScreenState extends State<StreakCelebrationScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  AnimationController? _controller;
  bool _started = false;
  bool _playedIgniteCoin = false;
  Map<String, DayMark>? _loadedDays;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    SfxService.instance.playFanfare();
    _loadedDays = widget.days;
    if (_loadedDays == null) {
      _loadDays();
    }
  }

  Future<void> _loadDays() async {
    final snapshot = await StudyLedger.load(
      now: widget.now,
      settle: false,
    );
    if (!mounted) return;
    setState(() {
      _loadedDays = snapshot.days;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Coinny.shouldAnimate(context)) {
      final controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1150),
      );
      controller.addListener(_onTick);
      _controller = controller;
      controller.forward();
    }
  }

  void _onTick() {
    final v = _controller?.value ?? 1.0;
    if (!_playedIgniteCoin && v >= 0.42) {
      _playedIgniteCoin = true;
      HapticFeedback.mediumImpact();
      SfxService.instance.playCoin(rate: 1.12, volume: 0.78);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  DayMark _markFor(DateTime date, DateTime today) {
    if (date == today) return DayMark.studied;
    final map = _loadedDays;
    if (map != null) {
      return map[StorageService.dayStamp(date)] ?? DayMark.none;
    }
    if (date.isBefore(today)) {
      final diff = today.difference(date).inDays;
      if (diff > 0 && diff < widget.grant.streakAfter) {
        return DayMark.studied;
      }
    }
    return DayMark.none;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final animate = Coinny.shouldAnimate(context);
    final controller = animate ? _controller : null;
    final clock = (widget.now ?? DateTime.now()).toLocal();
    final today = DateTime(clock.year, clock.month, clock.day);
    final monday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final water = WuXingColors.byName['水']!;

    Widget buildContent(double t) {
      // 0.0 -> 0.48 火焰点燃与放大；0.35 -> 0.78 数字翻滚切换；0.55 -> 1.0 周历盖章。
      final igniteT = Curves.easeOutBack.transform(
        (t / 0.52).clamp(0.0, 1.0),
      );
      final warmth = Curves.easeOutCubic.transform((t / 0.45).clamp(0.0, 1.0));
      final numberT = Curves.easeOutCubic.transform(
        ((t - 0.30) / 0.42).clamp(0.0, 1.0),
      );
      final weekT = Curves.easeOutCubic.transform(
        ((t - 0.48) / 0.45).clamp(0.0, 1.0),
      );
      final showNewNumber = !animate || numberT >= 0.45;
      final displayStreak = showNewNumber
          ? widget.grant.streakAfter
          : widget.grant.streakBefore;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CelebrationConfetti(
                      intense: widget.grant.streakAfter >= 7,
                      child: SizedBox(
                        width: 176,
                        height: 176,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (animate && t > 0.12 && t < 0.96)
                              CustomPaint(
                                size: const Size(176, 176),
                                painter: _FlameRingPainter(
                                  progress: ((t - 0.12) / 0.84).clamp(0.0, 1.0),
                                ),
                              ),
                            Transform.scale(
                              scale: animate ? (0.68 + 0.32 * igniteT) : 1.0,
                              child: _BigFlameEmblem(warmth: warmth),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // 超大翻滚连胜数字。
                    ClipRect(
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          animate
                              ? (showNewNumber
                                    ? (1.0 -
                                              ((numberT - 0.45) / 0.55).clamp(
                                                0.0,
                                                1.0,
                                              )) *
                                          24
                                    : -(numberT / 0.45).clamp(0.0, 1.0) * 24)
                              : 0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$displayStreak',
                              style: textTheme.displaySmall?.copyWith(
                                fontSize: 64,
                                height: 1.05,
                                fontWeight: FontWeight.w900,
                                color: AppColors.mapOrangeShadow,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '天连胜',
                              style: textTheme.headlineMedium?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.grant.streakBefore == 0
                          ? '今日打卡成功！第一缕火苗已点亮'
                          : '今日打卡成功 · 已从 ${widget.grant.streakBefore} 天推进到 ${widget.grant.streakAfter} 天',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.learningText,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: animate ? weekT : 1.0,
                      child: Transform.translate(
                        offset: Offset(0, animate ? (1 - weekT) * 18 : 0),
                        child: TactileCard(
                          color: AppColors.card,
                          borderColor: AppColors.border,
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  for (var i = 0; i < 7; i++)
                                    Expanded(
                                      child: _StreakDayCell(
                                        label: _weekdays[i],
                                        isToday:
                                            DateTime(
                                              monday.year,
                                              monday.month,
                                              monday.day + i,
                                            ) ==
                                            today,
                                        mark: _markFor(
                                          DateTime(
                                            monday.year,
                                            monday.month,
                                            monday.day + i,
                                          ),
                                          today,
                                        ),
                                        water: water,
                                        stampProgress: animate ? weekT : 1.0,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '每天几分钟，卦象规则自然成竹在胸',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TactileButton(
            label: '继续',
            trailingIcon: Icons.arrow_forward,
            large: true,
            onPressed: () {
              SfxService.instance.playTap();
              Navigator.of(context).pop();
            },
          ),
        ],
      );
    }

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: controller == null
                ? buildContent(1.0)
                : AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) => buildContent(controller.value),
                  ),
          ),
        ),
      ),
    );
  }
}

class _BigFlameEmblem extends StatelessWidget {
  final double warmth;

  const _BigFlameEmblem({required this.warmth});

  @override
  Widget build(BuildContext context) {
    final bg = Color.lerp(AppColors.unseenBg, AppColors.cheese, warmth)!;
    final border = Color.lerp(
      AppColors.unseenBorder,
      AppColors.border,
      warmth,
    )!;
    final flameColor = Color.lerp(
      AppColors.unseenBorder,
      AppColors.mapOrangeShadow,
      warmth,
    )!;

    return Container(
      width: 128,
      height: 128,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 3),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.85),
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: AppColors.mapOrange.withValues(alpha: 0.38 * warmth),
            blurRadius: 24 * warmth,
            spreadRadius: 2 * warmth,
          ),
        ],
      ),
      child: Icon(
        Icons.local_fire_department_rounded,
        size: 76,
        color: flameColor,
      ),
    );
  }
}

class _FlameRingPainter extends CustomPainter {
  final double progress;

  const _FlameRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = 62 + 24 * Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - progress).clamp(0.0, 1.0);

    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = AppColors.mapOrange.withValues(alpha: 0.45 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0 * alpha + 0.5,
    );

    const rayCount = 8;
    final rayPaint = Paint()
      ..color = AppColors.cheese.withValues(alpha: 0.9 * alpha)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < rayCount; i++) {
      final angle = (i * 2 * math.pi / rayCount) - math.pi / 2;
      final inner = 66 + 10 * progress;
      final outer = inner + 10 * (1.0 - progress * 0.4);
      canvas.drawLine(
        Offset(
          center.dx + math.cos(angle) * inner,
          center.dy + math.sin(angle) * inner,
        ),
        Offset(
          center.dx + math.cos(angle) * outer,
          center.dy + math.sin(angle) * outer,
        ),
        rayPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FlameRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _StreakDayCell extends StatelessWidget {
  final String label;
  final bool isToday;
  final DayMark mark;
  final WuXingColors water;
  final double stampProgress;

  const _StreakDayCell({
    required this.label,
    required this.isToday,
    required this.mark,
    required this.water,
    required this.stampProgress,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget circle;
    if (isToday) {
      final scale = 0.55 + 0.45 * Curves.easeOutBack.transform(stampProgress);
      circle = Transform.scale(
        scale: scale,
        child: Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: AppColors.cheese,
            shape: BoxShape.circle,
            border: Border.fromBorderSide(
              BorderSide(color: AppColors.mapOrange, width: 2.5),
            ),
            boxShadow: [
              BoxShadow(color: AppColors.shadow, offset: Offset(0, 2)),
            ],
          ),
          child: Icon(Icons.check_rounded, size: 19, color: scheme.primary),
        ),
      );
    } else if (mark == DayMark.studied) {
      circle = Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.cheese.withValues(alpha: 0.65),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border, width: 1.5),
        ),
        child: Icon(Icons.check_rounded, size: 17, color: scheme.primary),
      );
    } else if (mark == DayMark.frozen) {
      circle = Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: water.background,
          shape: BoxShape.circle,
          border: Border.all(
            color: water.foreground.withValues(alpha: 0.55),
            width: 1.5,
          ),
        ),
        child: Icon(Icons.shield, size: 15, color: water.foreground),
      );
    } else {
      circle = Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant, width: 1.5),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: isToday ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(height: 34, child: Center(child: circle)),
      ],
    );
  }
}
