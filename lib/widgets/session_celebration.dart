import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'tactile.dart';

/// 一次练习的结果，做完最后一题时由做题页算好传进来。
class SessionResult {
  /// 这次练习的标题，例如「今日学习」或章节名。
  final String title;
  final int total;

  /// 本次答错过的知识点数（同一个知识点只算一次）。
  final int missed;
  final Duration elapsed;
  final int streakDays;

  const SessionResult({
    required this.title,
    required this.total,
    required this.missed,
    required this.elapsed,
    required this.streakDays,
  });

  bool get perfect => missed == 0;

  /// 一次就答对的比例，0–100。
  int get accuracy => total == 0
      ? 100
      : ((total - missed).clamp(0, total) * 100 / total).round();
}

/// 练完一组后的正反馈页：Coinny 跳起来、彩片从身后炸开再飘着，
/// 下面是题数、一次答对率、用时三张成绩卡。样式对齐官网 demo 的完成页。
///
/// Coinny 现在用静态图配 Flutter 动画模拟 celebrate 的蹲—跳—落地。
/// Rive 授权确定后，可以只替换 [_JumpingCoinny] 换成 .riv。
class SessionCelebration extends StatefulWidget {
  final SessionResult result;
  final VoidCallback onDone;

  const SessionCelebration({
    super.key,
    required this.result,
    required this.onDone,
  });

  @override
  State<SessionCelebration> createState() => _SessionCelebrationState();
}

class _SessionCelebrationState extends State<SessionCelebration>
    with TickerProviderStateMixin {
  /// 入场：彩片炸开、各块依次升起、数字滚动。只播一次。
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  /// 循环：彩片漂浮、光晕呼吸、徽章浮动、药丸扫光。
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  /// Coinny 跳一次。
  late final AnimationController _jump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  Timer? _jumpTimer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // 系统开了「减少动态效果」时直接显示最终画面。
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      return;
    }
    HapticFeedback.mediumImpact();
    _intro.forward();
    _loop.repeat();
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _jump.forward(from: 0);
    });
    _jumpTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) _jump.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _jumpTimer?.cancel();
    _intro.dispose();
    _loop.dispose();
    _jump.dispose();
    super.dispose();
  }

  Animation<double> _seg(double begin, double end, [Curve curve = Curves.easeOutCubic]) {
    return CurvedAnimation(
      parent: _intro,
      curve: Interval(begin, end, curve: curve),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final result = widget.result;

    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Hero(
                              title: result.title,
                              intro: _intro,
                              loop: _loop,
                              jump: _jump,
                              burst: _seg(0.03, 0.55, Curves.easeOutBack),
                              pill: _seg(0.08, 0.38, Curves.easeOutBack),
                              mascot: _seg(0.06, 0.42, Curves.elasticOut),
                              starBadge: _seg(0.45, 0.65, Curves.easeOutBack),
                              flameBadge: _seg(0.52, 0.72, Curves.easeOutBack),
                              onMascotTap: () => _jump.forward(from: 0),
                            ),
                            const SizedBox(height: 4),
                            _Rise(
                              animation: _seg(0.28, 0.52, Curves.easeOutBack),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  result.perfect ? '完美通关！' : '本次练完了！',
                                  textAlign: TextAlign.center,
                                  style: text.headlineLarge?.copyWith(
                                    fontSize: 30,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _Rise(
                              animation: _seg(0.36, 0.6),
                              child: Text(
                                result.perfect
                                    ? '${result.total} 题全部一次答对，记得很牢。'
                                    : '答错的 ${result.missed} 题很快会再考你，再记一遍就好。',
                                textAlign: TextAlign.center,
                                style: text.bodyLarge?.copyWith(
                                  fontSize: 15,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (result.streakDays > 0) ...[
                              const SizedBox(height: 10),
                              _Rise(
                                animation: _seg(0.42, 0.64),
                                child: Center(
                                  child: Pill(
                                    label: '已连续学习 ${result.streakDays} 天',
                                    icon: Icons.local_fire_department,
                                    iconColor: AppColors.mapOrange,
                                    background: AppColors.card,
                                    foreground: scheme.primary,
                                    border: scheme.outlineVariant,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            _StatsRow(
                              result: result,
                              intro: _intro,
                              seg: _seg,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _Rise(
                    animation: _seg(0.7, 0.95),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 20),
                      child: TactileButton(
                        label: '继续',
                        trailingIcon: Icons.arrow_forward,
                        large: true,
                        onPressed: widget.onDone,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 从下往上淡入。
class _Rise extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const _Rise({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final v = animation.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
        );
      },
    );
  }
}

/// 彩片用的色板槽位，实际颜色从 ColorScheme 取。
enum _Hue {
  tertiaryFixed,
  tertiaryFixedDim,
  secondary,
  secondaryFixed,
  secondaryFixedDim,
  primaryFixed,
  primaryFixedDim,
  errorContainer;

  Color of(ColorScheme s) => switch (this) {
    _Hue.tertiaryFixed => s.tertiaryFixed,
    _Hue.tertiaryFixedDim => s.tertiaryFixedDim,
    _Hue.secondary => s.secondary,
    _Hue.secondaryFixed => s.secondaryFixed,
    _Hue.secondaryFixedDim => s.secondaryFixedDim,
    _Hue.primaryFixed => s.primaryFixed,
    _Hue.primaryFixedDim => s.primaryFixedDim,
    _Hue.errorContainer => s.errorContainer,
  };
}

class _Piece {
  /// 落点相对 Coinny 中心的偏移。
  final double x;
  final double y;
  final double w;
  final double h;
  final _Hue color;
  final double radius;
  final double rotation;
  final double opacity;

  const _Piece(
    this.x,
    this.y,
    this.w,
    this.h,
    this.color, {
    this.radius = 3,
    this.rotation = 0,
    this.opacity = 0.9,
  });
}

// 一圈彩片均匀散在 Coinny 四周，中间留空给角色。
const _pieces = [
  _Piece(-150, -125, 12, 12, _Hue.tertiaryFixedDim, radius: 6),
  _Piece(-82, -140, 16, 7, _Hue.secondaryFixed, radius: 4, rotation: 0.35),
  _Piece(36, -145, 7, 7, _Hue.secondaryFixedDim, radius: 4),
  _Piece(108, -132, 9, 14, _Hue.primaryFixed, rotation: 0.7),
  _Piece(166, -90, 10, 10, _Hue.errorContainer, radius: 5),
  _Piece(-178, -54, 8, 14, _Hue.tertiaryFixed, rotation: -0.52),
  _Piece(172, -18, 18, 8, _Hue.primaryFixedDim, radius: 4, rotation: 0.6, opacity: 0.8),
  _Piece(-156, 28, 16, 7, _Hue.secondary, radius: 4, rotation: 0.26, opacity: 0.35),
  _Piece(150, 62, 9, 9, _Hue.tertiaryFixedDim, radius: 5),
  _Piece(-172, 104, 8, 8, _Hue.primaryFixedDim, radius: 4),
  _Piece(-104, 128, 10, 10, _Hue.tertiaryFixed, rotation: 0.78),
  _Piece(118, 122, 16, 8, _Hue.secondaryFixedDim, radius: 4, rotation: -0.35),
  _Piece(176, 132, 8, 13, _Hue.primaryFixed, rotation: 0.44),
];

class _Hero extends StatelessWidget {
  final String title;
  final AnimationController intro;
  final AnimationController loop;
  final AnimationController jump;
  final Animation<double> burst;
  final Animation<double> pill;
  final Animation<double> mascot;
  final Animation<double> starBadge;
  final Animation<double> flameBadge;
  final VoidCallback onMascotTap;

  const _Hero({
    required this.title,
    required this.intro,
    required this.loop,
    required this.jump,
    required this.burst,
    required this.pill,
    required this.mascot,
    required this.starBadge,
    required this.flameBadge,
    required this.onMascotTap,
  });

  static const _height = 290.0;
  static const _mascotSize = 196.0;
  static const _centerY = 168.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cx = constraints.maxWidth / 2;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 光晕：抹茶、蜂蜜、杏色的柔光，慢慢呼吸。
              Positioned(
                left: cx - 120,
                top: _centerY - 120,
                child: AnimatedBuilder(
                  animation: loop,
                  builder: (context, _) {
                    final breathe = 0.92 + 0.07 * (1 + math.sin(loop.value * 2 * math.pi)) ;
                    return Transform.scale(
                      scale: breathe,
                      child: Container(
                        width: 240,
                        height: 240,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              scheme.tertiaryFixed.withValues(alpha: 0.55),
                              scheme.secondaryFixed.withValues(alpha: 0.3),
                              scheme.primaryFixed.withValues(alpha: 0.0),
                            ],
                            stops: const [0, 0.55, 1],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // 彩片
              AnimatedBuilder(
                animation: Listenable.merge([burst, loop]),
                builder: (context, _) {
                  final t = burst.value;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = 0; i < _pieces.length; i++)
                        _confetti(scheme, _pieces[i], i, cx, t, loop.value),
                    ],
                  );
                },
              ),
              // 本次完成的小药丸
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Center(
                  child: AnimatedBuilder(
                    animation: pill,
                    builder: (context, child) => Opacity(
                      opacity: pill.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -14 * (1 - pill.value)),
                        child: Transform.scale(scale: 0.85 + 0.15 * pill.value, child: child),
                      ),
                    ),
                    child: _ShimmerPill(label: '$title 已完成', loop: loop),
                  ),
                ),
              ),
              // 底座阴影：Coinny 跳得越高越小
              Positioned(
                left: cx - 70,
                top: _centerY + _mascotSize / 2 - 22,
                child: AnimatedBuilder(
                  animation: jump,
                  builder: (context, _) {
                    final lift = (-_JumpingCoinny.lift(jump.value) / 34).clamp(0.0, 1.0);
                    return Transform.scale(
                      scaleX: 1 - 0.3 * lift,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                        child: Container(
                          width: 140,
                          height: 22,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh.withValues(alpha: 0.85 - 0.4 * lift),
                            borderRadius: const BorderRadius.all(Radius.elliptical(70, 11)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Coinny
              Positioned(
                left: cx - _mascotSize / 2,
                top: _centerY - _mascotSize / 2,
                child: AnimatedBuilder(
                  animation: mascot,
                  builder: (context, child) => Opacity(
                    opacity: mascot.value.clamp(0.0, 1.0),
                    child: Transform.scale(scale: 0.4 + 0.6 * mascot.value, child: child),
                  ),
                  child: GestureDetector(
                    onTap: onMascotTap,
                    child: _JumpingCoinny(jump: jump, size: _mascotSize),
                  ),
                ),
              ),
              // 两侧小徽章
              Positioned(
                left: cx + 70,
                top: _centerY - 112,
                child: _Badge(
                  appear: starBadge,
                  loop: loop,
                  phase: 0,
                  size: 32,
                  child: const Icon(Icons.star_rounded, size: 20, color: AppColors.honey),
                ),
              ),
              Positioned(
                left: cx - 118,
                top: _centerY - 70,
                child: _Badge(
                  appear: flameBadge,
                  loop: loop,
                  phase: 0.35,
                  size: 28,
                  child: Icon(Icons.local_fire_department, size: 16, color: scheme.secondary),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _confetti(ColorScheme scheme, _Piece p, int i, double cx, double burstT, double loopT) {
    // 外层：从 Coinny 中心飞到落点；内层：落定后上下漂、轻轻摆。
    final phase = (i % 6) / 6;
    final wave = math.sin((loopT + phase) * 2 * math.pi);
    final settled = burstT.clamp(0.0, 1.0);
    final dy = settled * (i.isOdd ? -8 : -5) * (wave + 1) / 2;
    final angle = p.rotation + settled * (i % 3 == 0 ? -0.2 : 0.26) * wave;
    final scale = 0.2 + 0.8 * burstT;
    return Positioned(
      left: cx + p.x * burstT - p.w / 2,
      top: _centerY + p.y * burstT - p.h / 2 + dy,
      child: Opacity(
        opacity: (p.opacity * (burstT * 4).clamp(0.0, 1.0)).clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: angle,
          child: Transform.scale(
            scale: scale.clamp(0.0, 1.2),
            child: Container(
              width: p.w,
              height: p.h,
              decoration: BoxDecoration(
                color: p.color.of(scheme),
                borderRadius: BorderRadius.circular(p.radius),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Coinny 的蹲—跳—落地，模仿 Rive celebrate 的节奏（约 1.1 秒）。
class _JumpingCoinny extends StatelessWidget {
  final Animation<double> jump;
  final double size;

  const _JumpingCoinny({required this.jump, required this.size});

  static final _lift = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 6.0).chain(CurveTween(curve: Curves.easeOut)), weight: 15),
    TweenSequenceItem(tween: Tween(begin: 6.0, end: -34.0).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 30),
    TweenSequenceItem(tween: Tween(begin: -34.0, end: 0.0).chain(CurveTween(curve: Curves.easeInCubic)), weight: 30),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 25),
  ]);

  static final _squashY = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.88), weight: 15),
    TweenSequenceItem(tween: Tween(begin: 0.88, end: 1.07), weight: 20),
    TweenSequenceItem(tween: Tween(begin: 1.07, end: 1.0), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.9), weight: 10),
    TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)), weight: 15),
  ]);

  /// 当前帧的竖直位移（负数向上），底座阴影也用它。
  static double lift(double t) => _lift.transform(t);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: jump,
      builder: (context, child) {
        final t = jump.value;
        final sy = _squashY.transform(t);
        // 体积大致守恒：竖着压扁时横向变宽。
        final sx = 1 / math.sqrt(sy);
        // 跳到最高时轻轻歪一下头。
        final tilt = math.sin(t * math.pi) * 0.06;
        return Transform.translate(
          offset: Offset(0, lift(t)),
          child: Transform.rotate(
            angle: tilt,
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(sx, sy, 1),
              child: child,
            ),
          ),
        );
      },
      child: Image.asset(
        'assets/images/coinny.png',
        width: size,
        height: size,
        semanticLabel: 'Coinny 在庆祝',
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final Animation<double> appear;
  final AnimationController loop;
  final double phase;
  final double size;
  final Widget child;

  const _Badge({
    required this.appear,
    required this.loop,
    required this.phase,
    required this.size,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([appear, loop]),
      builder: (context, child) {
        final a = appear.value;
        final wave = math.sin((loop.value + phase) * 2 * math.pi);
        return Opacity(
          opacity: a.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -2.5 * (wave + 1) * a),
            child: Transform.rotate(
              angle: -0.5 * (1 - a) + 0.12 * wave * a,
              child: Transform.scale(scale: a, child: child),
            ),
          ),
        );
      },
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.border.withValues(alpha: 0.15),
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

/// 蜂蜜色小药丸，每轮循环有一道光从左扫到右。
class _ShimmerPill extends StatelessWidget {
  final String label;
  final AnimationController loop;

  const _ShimmerPill({required this.label, required this.loop});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: scheme.tertiaryContainer.withValues(alpha: 0.25),
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Stack(
          children: [
            Container(
              color: scheme.tertiaryFixed,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star_rounded, size: 16, color: scheme.tertiaryContainer),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        color: scheme.onTertiaryFixed,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: loop,
                  builder: (context, _) {
                    // 前 45% 的时间扫过去，剩下的时间停在右边外面。
                    final p = (loop.value / 0.45).clamp(0.0, 1.0);
                    return FractionalTranslation(
                      translation: Offset(-1.2 + 2.4 * p, 0),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0x00FFFFFF), Color(0xBFFFFFFF), Color(0x00FFFFFF)],
                            stops: [0.3, 0.5, 0.7],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final SessionResult result;
  final AnimationController intro;
  final Animation<double> Function(double, double, [Curve]) seg;

  const _StatsRow({required this.result, required this.intro, required this.seg});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = seg(0.55, 1.0);
    final seconds = result.elapsed.inSeconds;
    final perQuestion = result.total == 0 ? 0 : seconds / result.total;
    return AnimatedBuilder(
      animation: count,
      builder: (context, _) {
        final t = count.value;
        int roll(int target) => (target * t).round();
        return Row(
          children: [
            Expanded(
              child: _Rise(
                animation: seg(0.5, 0.72),
                child: _StatCard(
                  icon: Icons.task_alt,
                  iconColor: scheme.tertiaryContainer,
                  label: '题数',
                  value: '${roll(result.total)}',
                  valueColor: scheme.primary,
                  chip: '本次完成',
                  chipBackground: scheme.tertiaryFixed,
                  chipForeground: scheme.onTertiaryFixed,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Rise(
                animation: seg(0.56, 0.78),
                child: _StatCard(
                  icon: Icons.track_changes,
                  iconColor: scheme.secondary,
                  label: '正确率',
                  value: '${roll(result.accuracy)}%',
                  valueColor: scheme.secondary,
                  chip: _accuracyChip(result.accuracy),
                  chipBackground: scheme.secondaryFixed,
                  chipForeground: scheme.onSecondaryFixed,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Rise(
                animation: seg(0.62, 0.84),
                child: _StatCard(
                  icon: Icons.timer_outlined,
                  iconColor: scheme.primary,
                  label: '用时',
                  value: _formatTime(roll(seconds)),
                  valueColor: scheme.primary,
                  chip: _speedChip(perQuestion.toDouble()),
                  chipBackground: scheme.primaryFixed,
                  chipForeground: scheme.onPrimaryFixedVariant,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;
  final String chip;
  final Color chipBackground;
  final Color chipForeground;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.chip,
    required this.chipBackground,
    required this.chipForeground,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: scheme.outlineVariant, offset: const Offset(0, 4)),
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.06),
            offset: const Offset(0, 8),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: text.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: chipBackground,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              chip,
              maxLines: 1,
              style: text.labelSmall?.copyWith(color: chipForeground),
            ),
          ),
        ],
      ),
    );
  }
}

String _accuracyChip(int accuracy) {
  if (accuracy == 100) return '一次全对';
  if (accuracy >= 80) return '状态不错';
  if (accuracy >= 50) return '还要再练';
  return '多看几遍表';
}

String _speedChip(double secondsPerQuestion) {
  if (secondsPerQuestion <= 10) return '反应很快';
  if (secondsPerQuestion <= 20) return '节奏稳定';
  return '慢慢来也行';
}

String _formatTime(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
