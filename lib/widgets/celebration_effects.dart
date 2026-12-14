import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../screens/study_session_screen.dart';
import '../services/storage_service.dart';
import '../services/study_ledger.dart';
import '../theme/app_theme.dart';
import 'coinny.dart';
import 'tactile.dart';

bool _celebrationAnimationsEnabled(BuildContext context) =>
    Coinny.shouldAnimate(context);

/// 结算页头部背后的礼花纸带与方孔小铜钱喷发特效（单次有限时长，不循环）。
class CelebrationConfetti extends StatefulWidget {
  final Widget? child;
  final bool intense;

  const CelebrationConfetti({
    super.key,
    this.child,
    this.intense = false,
  });

  @override
  State<CelebrationConfetti> createState() => _CelebrationConfettiState();
}

class _CelebrationConfettiState extends State<CelebrationConfetti>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  late List<_ConfettiParticle> _particles;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _particles = _ConfettiParticle.generate(widget.intense ? 46 : 26);
  }

  @override
  void didUpdateWidget(covariant CelebrationConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.intense != widget.intense) {
      _particles = _ConfettiParticle.generate(widget.intense ? 46 : 26);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_celebrationAnimationsEnabled(context)) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1350),
      )..forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animate = _celebrationAnimationsEnabled(context);
    final controller = animate ? _controller : null;
    if (!animate || controller == null) {
      return widget.child ?? const SizedBox.shrink();
    }

    final layer = IgnorePointer(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.value;
          if (t <= 0.0 || t >= 1.0) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            painter: _ConfettiPainter(progress: t, particles: _particles),
          );
        },
      ),
    );

    if (widget.child == null) {
      return SizedBox(height: 180, width: double.infinity, child: layer);
    }

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -100,
          right: -100,
          top: -48,
          bottom: -36,
          child: layer,
        ),
        widget.child!,
      ],
    );
  }
}

class _ConfettiParticle {
  final double vx;
  final double vy;
  final double gravity;
  final double baseAngle;
  final double spin;
  final double flipSpeed;
  final double size;
  final Color color;
  final bool isCoin;
  final double delay;

  const _ConfettiParticle({
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.baseAngle,
    required this.spin,
    required this.flipSpeed,
    required this.size,
    required this.color,
    required this.isCoin,
    required this.delay,
  });

  static const List<Color> _palette = [
    AppColors.cheese,
    AppColors.stageSymbols,
    AppColors.mapOrange,
    AppColors.stageReading,
  ];

  static List<_ConfettiParticle> generate(int count) {
    final rng = math.Random(2026);
    final list = <_ConfettiParticle>[];
    for (var i = 0; i < count; i++) {
      final spread = (i / math.max(1, count - 1)) - 0.5;
      final jitter = (rng.nextDouble() - 0.5) * 0.42;
      final angle = -math.pi / 2 + (spread * 1.95) + jitter;
      final speed = 115.0 + rng.nextDouble() * 115.0;
      final isCoin = i % 4 == 1;
      list.add(
        _ConfettiParticle(
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed - 24.0,
          gravity: 250.0 + rng.nextDouble() * 90.0,
          baseAngle: rng.nextDouble() * math.pi * 2,
          spin: (rng.nextBool() ? 1 : -1) * (3.0 + rng.nextDouble() * 5.0),
          flipSpeed: 4.0 + rng.nextDouble() * 6.0,
          size: isCoin
              ? (10.5 + rng.nextDouble() * 3.0)
              : (8.5 + rng.nextDouble() * 4.5),
          color: _palette[i % _palette.length],
          isCoin: isCoin,
          delay: rng.nextDouble() * 0.12,
        ),
      );
    }
    return list;
  }
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_ConfettiParticle> particles;

  const _ConfettiPainter({
    required this.progress,
    required this.particles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.54);

    for (final p in particles) {
      if (progress <= p.delay) continue;
      final localT = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      // 物理抛物线，前期冲出快、后期柔和飘落。
      final motionT = Curves.easeOutQuad.transform(localT) * 1.05;
      final dx = p.vx * motionT;
      final dy = p.vy * motionT + 0.5 * p.gravity * localT * localT;
      final alpha = localT < 0.66
          ? 1.0
          : (1.0 - (localT - 0.66) / 0.34).clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;

      final pos = origin.translate(dx, dy);
      final flip = math.cos(localT * p.flipSpeed + p.baseAngle);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.baseAngle + p.spin * localT);

      if (p.isCoin) {
        _paintMiniCoin(canvas, p.size, flip, alpha);
      } else {
        _paintRibbon(canvas, p.size, p.color, flip, alpha);
      }
      canvas.restore();
    }
  }

  void _paintRibbon(
    Canvas canvas,
    double size,
    Color color,
    double flip,
    double alpha,
  ) {
    final w = size * 1.15;
    final h = (size * 0.58 * flip.abs()).clamp(2.0, size);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = color.withValues(alpha: alpha),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color = AppColors.border.withValues(alpha: 0.45 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  void _paintMiniCoin(
    Canvas canvas,
    double diameter,
    double flip,
    double alpha,
  ) {
    final scaleX = flip.abs().clamp(0.32, 1.0);
    canvas.scale(scaleX, 1.0);
    final r = diameter / 2;
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()..color = AppColors.cheese.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = AppColors.border.withValues(alpha: 0.85 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    final holeSize = diameter * 0.32;
    final hole = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: holeSize, height: holeSize),
      const Radius.circular(0.8),
    );
    canvas.drawRRect(
      hole,
      Paint()..color = AppColors.page.withValues(alpha: alpha),
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..color = AppColors.border.withValues(alpha: 0.8 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.particles != particles;
}

/// 结算页三格战绩卡（答题 / 答对 / 正确率跳字 + 全对金章）。
class CelebrationStatsRow extends StatelessWidget {
  final SessionResult result;

  const CelebrationStatsRow({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final animate = _celebrationAnimationsEnabled(context);
    final percent = result.answered == 0
        ? 0
        : (result.correct * 100 / result.answered).round();
    final isPerfect = result.answered > 0 && result.correct >= result.answered;

    Widget wrapEntry(int delayMs, Widget child) {
      if (!animate) return child;
      return SpringEntry(
        delay: Duration(milliseconds: delayMs),
        child: child,
      );
    }

    Widget statCard({
      required String label,
      required Widget valueWidget,
      bool highlightGold = false,
      Widget? badge,
    }) {
      final card = TactileCard(
        color: highlightGold ? AppColors.learningBg : AppColors.card,
        borderColor: highlightGold ? AppColors.mapOrange : AppColors.border,
        shadowColor: highlightGold
            ? AppColors.mapOrangeShadow.withValues(alpha: 0.35)
            : null,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            valueWidget,
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: highlightGold ? AppColors.learningText : null,
              ),
            ),
          ],
        ),
      );

      if (badge == null) return card;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(width: double.infinity, child: card),
          Positioned(top: -9, right: 6, child: badge),
        ],
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final accuracyColor = isPerfect ? AppColors.learningText : scheme.primary;

    final Widget accuracyValue = animate
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: percent.toDouble()),
            duration: const Duration(milliseconds: 480),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) {
              return Text(
                '${val.round()}%',
                style: textTheme.headlineSmall?.copyWith(color: accuracyColor),
              );
            },
          )
        : Text(
            '$percent%',
            style: textTheme.headlineSmall?.copyWith(color: accuracyColor),
          );

    final Widget? perfectBadge = isPerfect
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: const ShapeDecoration(
              color: AppColors.cheese,
              shape: StadiumBorder(
                side: BorderSide(color: AppColors.border, width: 1.5),
              ),
              shadows: [
                BoxShadow(color: AppColors.shadow, offset: Offset(0, 1.5)),
              ],
            ),
            child: Text(
              '全对',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          )
        : null;

    return Row(
      children: [
        Expanded(
          child: wrapEntry(
            40,
            statCard(
              label: '答题',
              valueWidget: Text(
                '${result.answered}',
                style: textTheme.headlineSmall?.copyWith(color: scheme.primary),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: wrapEntry(
            100,
            statCard(
              label: '答对',
              valueWidget: Text(
                '${result.correct}',
                style: textTheme.headlineSmall?.copyWith(
                  color: scheme.secondary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: wrapEntry(
            160,
            statCard(
              label: '正确率',
              valueWidget: accuracyValue,
              highlightGold: isPerfect,
              badge: perfectBadge,
            ),
          ),
        ),
      ],
    );
  }
}

/// 当日首次打卡推进连胜（`grant.streakExtended == true`）时的连胜点亮仪式卡。
class StreakIgnitionCard extends StatelessWidget {
  static const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  final RewardGrant grant;
  final Map<String, DayMark>? days;

  const StreakIgnitionCard({
    super.key,
    required this.grant,
    this.days,
  });

  DayMark _resolveMark({
    required DateTime date,
    required DateTime today,
  }) {
    if (date == today) return DayMark.studied;
    final explicit = days;
    if (explicit != null) {
      return explicit[StorageService.dayStamp(date)] ?? DayMark.none;
    }
    if (date.isBefore(today)) {
      final diff = StudyLedger.calendarDaysBetween(date, today);
      if (diff > 0 && diff < grant.streakAfter) {
        return DayMark.studied;
      }
    }
    return DayMark.none;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final animate = _celebrationAnimationsEnabled(context);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final water = WuXingColors.byName['水']!;

    final flameBadge = animate
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 560),
            curve: Curves.easeOutBack,
            builder: (context, t, _) {
              final clamped = t.clamp(0.0, 1.0);
              final pop = 0.8 + 0.2 * t;
              return Transform.scale(
                scale: pop,
                child: _FlameBadgeBox(warmth: clamped),
              );
            },
          )
        : const _FlameBadgeBox(warmth: 1.0);

    final card = TactileCard(
      color: AppColors.card,
      borderColor: AppColors.mapOrange,
      shadowColor: AppColors.mapOrangeShadow.withValues(alpha: 0.28),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              flameBadge,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今日打卡成功 · 连胜 ${grant.streakAfter} 天！',
                      style: textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      grant.streakBefore == 0
                          ? '第一缕火苗已点亮，明天继续续上连胜'
                          : '从 ${grant.streakBefore} 天推进到 ${grant.streakAfter} 天，手气正旺',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.learningText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.learningBg.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.22),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _WeekDayStamp(
                      label: _weekdays[i],
                      isToday: DateTime(
                            monday.year,
                            monday.month,
                            monday.day + i,
                          ) ==
                          today,
                      mark: _resolveMark(
                        date: DateTime(
                          monday.year,
                          monday.month,
                          monday.day + i,
                        ),
                        today: today,
                      ),
                      water: water,
                      animate: animate,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    if (!animate) return card;
    return SpringEntry(
      delay: const Duration(milliseconds: 180),
      child: card,
    );
  }
}

class _FlameBadgeBox extends StatelessWidget {
  final double warmth;

  const _FlameBadgeBox({required this.warmth});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = Color.lerp(AppColors.unseenBg, AppColors.cheese, warmth)!;
    final border = Color.lerp(
      AppColors.unseenBorder,
      AppColors.border,
      warmth,
    )!;
    final iconColor = Color.lerp(
      scheme.outline,
      AppColors.mapOrangeShadow,
      warmth,
    )!;

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.mapOrange.withValues(alpha: 0.35 * warmth),
            blurRadius: 10 * warmth,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        warmth < 0.35
            ? Icons.local_fire_department_outlined
            : Icons.local_fire_department,
        size: 24,
        color: iconColor,
      ),
    );
  }
}

class _WeekDayStamp extends StatelessWidget {
  final String label;
  final bool isToday;
  final DayMark mark;
  final WuXingColors water;
  final bool animate;

  const _WeekDayStamp({
    required this.label,
    required this.isToday,
    required this.mark,
    required this.water,
    required this.animate,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget circle;
    if (isToday) {
      final stamped = Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: AppColors.cheese,
          shape: BoxShape.circle,
          border: Border.fromBorderSide(
            BorderSide(color: AppColors.mapOrange, width: 2),
          ),
          boxShadow: [
            BoxShadow(color: AppColors.shadow, offset: Offset(0, 1.5)),
          ],
        ),
        child: Icon(Icons.check_rounded, size: 17, color: scheme.primary),
      );
      circle = animate
          ? TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (context, t, child) {
                return Transform.scale(scale: 0.55 + 0.45 * t, child: child);
              },
              child: stamped,
            )
          : stamped;
    } else if (mark == DayMark.studied) {
      circle = Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: AppColors.cheese.withValues(alpha: 0.65),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border, width: 1.5),
        ),
        child: Icon(Icons.check_rounded, size: 15, color: scheme.primary),
      );
    } else if (mark == DayMark.frozen) {
      circle = Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: water.background,
          shape: BoxShape.circle,
          border: Border.all(
            color: water.foreground.withValues(alpha: 0.55),
            width: 1.5,
          ),
        ),
        child: Icon(Icons.shield, size: 13, color: water.foreground),
      );
    } else {
      circle = Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest.withValues(alpha: 0.7),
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
        const SizedBox(height: 6),
        SizedBox(height: 28, child: Center(child: circle)),
      ],
    );
  }
}
