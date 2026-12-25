import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/study_session_screen.dart';
import '../services/sfx_service.dart';
import '../services/study_ledger.dart';
import '../theme/app_theme.dart';
import 'coinny.dart';
import 'copper_coin.dart';
import 'tactile.dart';

bool _celebrationAnimationsEnabled(BuildContext context) =>
    Coinny.shouldAnimate(context);

/// 多邻国风格的两段式结算舞台：
/// 1) 开场特写阶段（0.0 ~ 0.48）：背后展开斜向动感色带与星芒，超大 Coinny（256px）居中欢呼 + 大号主标题；
/// 2) 收拢过渡阶段（0.48 ~ 1.0）：色带淡出，Coinny 顺滑缩小上移到 204px 占比，下方信息卡与按钮依次弹入；
/// 3) 若传入 [coinGrant]，右上角出现顶栏铜钱计数胶囊，多枚铜钱从 [coinSourceKey] 呈弧线飞入并逐枚撞击计数跳增。
/// 点击屏幕可提前跳过特写直接进入信息展示。
class TwoStageCelebrationLayout extends StatefulWidget {
  final String headline;
  final String subtitle;
  final bool intense;
  final List<Widget> bodyCards;
  final Widget bottomBar;
  final RewardGrant? coinGrant;
  final GlobalKey? coinSourceKey;

  const TwoStageCelebrationLayout({
    super.key,
    required this.headline,
    required this.subtitle,
    required this.intense,
    required this.bodyCards,
    required this.bottomBar,
    this.coinGrant,
    this.coinSourceKey,
  });

  @override
  State<TwoStageCelebrationLayout> createState() =>
      _TwoStageCelebrationLayoutState();
}

class _TwoStageCelebrationLayoutState extends State<TwoStageCelebrationLayout>
    with TickerProviderStateMixin {
  final _stageKey = GlobalKey();
  final _coinTargetKey = GlobalKey();

  AnimationController? _controller;
  AnimationController? _coinFlyController;
  bool _started = false;
  bool _coinFlyStarted = false;
  int _landedCoins = 0;
  List<_FlyingCoinSpec> _flyingCoins = const [];

  int get _coinBurstCount {
    final total = widget.coinGrant?.totalCoins ?? 0;
    if (total <= 0) return 0;
    return (total / 4).round().clamp(5, 8);
  }

  @override
  void initState() {
    super.initState();
    _flyingCoins = _FlyingCoinSpec.generate(_coinBurstCount);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_celebrationAnimationsEnabled(context)) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1650),
      )..addListener(_onMainTick);
      if ((widget.coinGrant?.totalCoins ?? 0) > 0) {
        _coinFlyController = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 920),
        )..addListener(_onCoinFlyTick);
      }
      _controller!.forward();
    }
  }

  void _onMainTick() {
    if (_coinFlyStarted) return;
    final fly = _coinFlyController;
    final main = _controller;
    if (fly == null || main == null) return;
    if (main.value >= 0.72) {
      _coinFlyStarted = true;
      fly.forward(from: 0);
    }
  }

  void _onCoinFlyTick() {
    final fly = _coinFlyController;
    if (fly == null || _flyingCoins.isEmpty) return;
    final t = fly.value;
    var landed = 0;
    for (final spec in _flyingCoins) {
      if (t >= spec.endTime) landed++;
    }
    if (landed > _landedCoins) {
      for (var i = _landedCoins; i < landed; i++) {
        // 避免高频重叠刺耳：每隔一枚或首尾枚敲击清脆铜钱声。
        if (i == 0 || i == _flyingCoins.length - 1 || i.isEven) {
          SfxService.instance.playCoin(
            rate: 1.02 + i * 0.045,
            volume: 0.72,
          );
        }
      }
      HapticFeedback.selectionClick();
      _landedCoins = landed;
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onMainTick);
    _controller?.dispose();
    _coinFlyController?.removeListener(_onCoinFlyTick);
    _coinFlyController?.dispose();
    super.dispose();
  }

  void _skipHeroIfPlaying() {
    final c = _controller;
    if (c != null && c.isAnimating && c.value < 0.55) {
      c.animateTo(
        1.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Offset? _centerInStage(GlobalKey? key) {
    if (key == null) return null;
    final stageBox = _stageKey.currentContext?.findRenderObject();
    final box = key.currentContext?.findRenderObject();
    if (stageBox is! RenderBox || !stageBox.hasSize) return null;
    if (box is! RenderBox || !box.hasSize) return null;
    final globalCenter = box.localToGlobal(
      Offset(box.size.width / 2, box.size.height / 2),
    );
    return stageBox.globalToLocal(globalCenter);
  }

  @override
  Widget build(BuildContext context) {
    final animate = _celebrationAnimationsEnabled(context);
    final controller = animate ? _controller : null;
    final flyController = animate ? _coinFlyController : null;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final coinGrant = widget.coinGrant;
    final hasCoinFlight = coinGrant != null && coinGrant.totalCoins > 0;
    final balanceBefore = hasCoinFlight
        ? math.max(0, coinGrant.balanceAfter - coinGrant.totalCoins)
        : 0;

    final animationListenable = Listenable.merge([
      ?controller,
      ?flyController,
    ]);

    Widget buildFrame(double t, double flyT) {
      // Stage 1: 0.0..0.46 角色特写；Stage 2: 0.46..0.78 缩小并上移；0.56..1.0 下方卡片依次弹入。
      final ribbonIn = Curves.easeOutBack.transform(
        (t / 0.22).clamp(0.0, 1.0),
      );
      final settleT = Curves.easeInOutCubic.transform(
        ((t - 0.44) / 0.34).clamp(0.0, 1.0),
      );
      final ribbonOpacity = animate
          ? (ribbonIn.clamp(0.0, 1.0) * (1.0 - settleT)).clamp(0.0, 1.0)
          : 0.0;

      // Coinny 尺寸从 256px 特写顺滑缩至 204px（比原先 140px 大幅提升视觉占比）。
      final coinnySize = animate ? (256.0 - 52.0 * settleT) : 204.0;
      // 特写期把角色推向屏幕中央，过渡期顺滑上移归位。
      final screenHeight = MediaQuery.sizeOf(context).height;
      final heroTopSpacer = animate
          ? ((screenHeight * 0.12).clamp(42.0, 102.0) * (1.0 - settleT))
          : 4.0;

      final headlineSize = animate ? (30.0 - 6.0 * settleT) : 24.0;
      final subtitleOpacity = animate
          ? Curves.easeOut.transform(((t - 0.54) / 0.24).clamp(0.0, 1.0))
          : 1.0;

      // 顶栏铜钱胶囊入场与落袋撞击弹跳计算。
      final counterReveal = animate
          ? Curves.easeOutCubic.transform(((t - 0.48) / 0.22).clamp(0.0, 1.0))
          : 1.0;
      var landedRatio = 1.0;
      var counterImpact = 0.0;
      if (animate && hasCoinFlight && _flyingCoins.isNotEmpty) {
        if (!_coinFlyStarted) {
          landedRatio = 0.0;
        } else {
          var landedCount = 0;
          for (final spec in _flyingCoins) {
            if (flyT >= spec.endTime) {
              landedCount++;
              final sinceLand = (flyT - spec.endTime) / 0.14;
              if (sinceLand >= 0 && sinceLand < 1.0) {
                counterImpact = math.max(
                  counterImpact,
                  math.sin(sinceLand * math.pi),
                );
              }
            }
          }
          landedRatio = landedCount / _flyingCoins.length;
        }
      }
      final displayedBalance = hasCoinFlight
          ? (balanceBefore + (coinGrant.totalCoins * landedRatio).round())
          : 0;

      // 飞币层坐标计算。
      final showFlightLayer =
          animate &&
          hasCoinFlight &&
          _coinFlyStarted &&
          flyT > 0.0 &&
          flyT < 1.0;
      final stageSize = MediaQuery.sizeOf(context);
      final targetPos =
          _centerInStage(_coinTargetKey) ?? Offset(stageSize.width - 56, 56);
      final sourcePos =
          _centerInStage(widget.coinSourceKey) ??
          Offset(stageSize.width * 0.22, stageSize.height * 0.64);

      return GestureDetector(
        key: _stageKey,
        behavior: HitTestBehavior.translucent,
        onTap: _skipHeroIfPlaying,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 特写期斜向动感色带 + 浮空星芒（仿多邻国图一）。
            if (ribbonOpacity > 0.01)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: ribbonOpacity,
                    child: CustomPaint(
                      painter: _HeroSpeedRibbonPainter(
                        slideProgress: ribbonIn.clamp(0.0, 1.0),
                        intense: widget.intense,
                      ),
                    ),
                  ),
                ),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasCoinFlight)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Opacity(
                          opacity: counterReveal,
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - counterReveal) * -10),
                            child: Transform.scale(
                              scale: 1.0 + 0.14 * counterImpact,
                              child: _TopCoinCounterPill(
                                key: _coinTargetKey,
                                coins: displayedBalance,
                                glow: counterImpact,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(height: heroTopSpacer),
                            CelebrationConfetti(
                              intense: widget.intense,
                              child: Center(
                                child: SizedBox(
                                  width: coinnySize,
                                  height: coinnySize,
                                  child: Coinny(
                                    size: coinnySize,
                                    mood: CoinnyMood.celebrate,
                                    semanticLabel: 'Coinny 在庆祝',
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: animate ? (18 - 6 * settleT) : 12),
                            Text(
                              widget.headline,
                              textAlign: TextAlign.center,
                              style: textTheme.headlineMedium?.copyWith(
                                fontSize: headlineSize,
                                fontWeight: FontWeight.w900,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Opacity(
                              opacity: subtitleOpacity,
                              child: Text(
                                widget.subtitle,
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(height: 18),
                            for (var i = 0; i < widget.bodyCards.length; i++)
                              _StaggeredReveal(
                                progress: animate
                                    ? (((t - (0.56 + i * 0.08)) / 0.24).clamp(
                                        0.0,
                                        1.0,
                                      ))
                                    : 1.0,
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    bottom: i == widget.bodyCards.length - 1
                                        ? 0
                                        : 12,
                                  ),
                                  child: widget.bodyCards[i],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _StaggeredReveal(
                      progress: animate
                          ? (((t - 0.68) / 0.24).clamp(0.0, 1.0))
                          : 1.0,
                      child: widget.bottomBar,
                    ),
                  ],
                ),
              ),
            ),
            // 铜钱弧线飞入顶栏计数胶囊的收集特效层。
            if (showFlightLayer)
              Positioned.fill(
                child: IgnorePointer(
                  child: Stack(
                    children: [
                      for (final spec in _flyingCoins)
                        if (flyT >= spec.startTime && flyT <= spec.endTime)
                          _buildFlyingCoin(
                            spec: spec,
                            progress:
                                ((flyT - spec.startTime) /
                                        (spec.endTime - spec.startTime))
                                    .clamp(0.0, 1.0),
                            source: sourcePos,
                            target: targetPos,
                          ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      body: AppBackground(
        constrainContent: false,
        child: controller == null
            ? buildFrame(1.0, 1.0)
            : AnimatedBuilder(
                animation: animationListenable,
                builder: (context, _) => buildFrame(
                  controller.value,
                  flyController?.value ?? 1.0,
                ),
              ),
      ),
    );
  }

  Widget _buildFlyingCoin({
    required _FlyingCoinSpec spec,
    required double progress,
    required Offset source,
    required Offset target,
  }) {
    final eased = Curves.easeInOutCubic.transform(progress);
    final control = Offset(
      (source.dx + target.dx) * 0.5 + spec.arcOffsetX,
      math.min(source.dy, target.dy) + spec.arcOffsetY,
    );
    final u = 1.0 - eased;
    final x =
        u * u * source.dx + 2 * u * eased * control.dx + eased * eased * target.dx;
    final y =
        u * u * source.dy + 2 * u * eased * control.dy + eased * eased * target.dy;
    final scale = progress < 0.2
        ? 0.65 + 0.55 * (progress / 0.2)
        : (1.2 - 0.35 * ((progress - 0.2) / 0.8));
    final opacity = progress > 0.86
        ? (1.0 - (progress - 0.86) / 0.14).clamp(0.0, 1.0)
        : 1.0;

    return Positioned(
      left: x - 13,
      top: y - 13,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: spec.spin * progress,
          child: Transform.scale(
            scale: scale,
            child: const CopperCoinIcon(size: 26),
          ),
        ),
      ),
    );
  }
}

class _FlyingCoinSpec {
  final double startTime;
  final double endTime;
  final double arcOffsetX;
  final double arcOffsetY;
  final double spin;

  const _FlyingCoinSpec({
    required this.startTime,
    required this.endTime,
    required this.arcOffsetX,
    required this.arcOffsetY,
    required this.spin,
  });

  static List<_FlyingCoinSpec> generate(int count) {
    if (count <= 0) return const [];
    final list = <_FlyingCoinSpec>[];
    for (var i = 0; i < count; i++) {
      final spread = count == 1 ? 0.0 : (i / (count - 1)) - 0.5;
      final start = i * 0.055;
      final end = (start + 0.56).clamp(0.35, 0.98);
      list.add(
        _FlyingCoinSpec(
          startTime: start,
          endTime: end,
          arcOffsetX: spread * 140.0 + (i.isEven ? -24.0 : 28.0),
          arcOffsetY: -36.0 - (i % 3) * 26.0,
          spin: (i.isEven ? 1 : -1) * (math.pi * 1.4),
        ),
      );
    }
    return list;
  }
}

/// 结算页右上角仿地图顶栏风格的铜钱计数胶囊，支持落袋撞击发光。
class _TopCoinCounterPill extends StatelessWidget {
  final int coins;
  final double glow;

  const _TopCoinCounterPill({
    super.key,
    required this.coins,
    required this.glow,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = Color.lerp(
      scheme.surfaceContainerLowest,
      AppColors.learningBg,
      glow.clamp(0.0, 1.0),
    )!;
    final border = Color.lerp(
      AppColors.border.withValues(alpha: 0.65),
      AppColors.mapOrange,
      glow.clamp(0.0, 1.0),
    )!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border, width: 2)),
        shadows: [
          const BoxShadow(color: AppColors.unseenBar, offset: Offset(0, 2.5)),
          if (glow > 0.05)
            BoxShadow(
              color: AppColors.cheese.withValues(alpha: 0.55 * glow),
              blurRadius: 12 * glow,
              spreadRadius: 1 * glow,
            ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CopperCoinIcon(size: 18),
          const SizedBox(width: 6),
          Text(
            '$coins',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _StaggeredReveal extends StatelessWidget {
  final double progress;
  final Widget child;

  const _StaggeredReveal({required this.progress, required this.child});

  @override
  Widget build(BuildContext context) {
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    return Opacity(
      opacity: eased,
      child: Transform.translate(
        offset: Offset(0, (1.0 - eased) * 26),
        child: child,
      ),
    );
  }
}

/// 开场特写期背后的斜向速度色带与菱形星点（温润抹茶/芝士金配色，呼应多邻国图一）。
class _HeroSpeedRibbonPainter extends CustomPainter {
  final double slideProgress;
  final bool intense;

  const _HeroSpeedRibbonPainter({
    required this.slideProgress,
    required this.intense,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bandColor = intense ? AppColors.cheese : AppColors.stageSymbols;
    final bandCenterY = size.height * 0.36;
    final bandHeight = size.height * 0.30;

    canvas.save();
    canvas.translate(size.width * 0.5, bandCenterY);
    canvas.rotate(-0.14);

    final sweepWidth = size.width * 1.45 * slideProgress;
    final mainRect = Rect.fromCenter(
      center: Offset.zero,
      width: sweepWidth,
      height: bandHeight,
    );
    canvas.drawRect(
      mainRect,
      Paint()..color = bandColor.withValues(alpha: 0.26),
    );

    // 上下两条轻微错位的速度亮条。
    final topStripe = Rect.fromLTWH(
      -sweepWidth * 0.45,
      -bandHeight * 0.36,
      sweepWidth * 0.62,
      14,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(topStripe, const Radius.circular(8)),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );

    final bottomStripe = Rect.fromLTWH(
      -sweepWidth * 0.12,
      bandHeight * 0.26,
      sweepWidth * 0.52,
      12,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bottomStripe, const Radius.circular(8)),
      Paint()..color = Colors.white.withValues(alpha: 0.38),
    );
    canvas.restore();

    // 色带下方的金色小菱形星点。
    final diamonds = [
      (Offset(size.width * 0.16, size.height * 0.57), 16.0),
      (Offset(size.width * 0.08, size.height * 0.65), 9.0),
      (Offset(size.width * 0.86, size.height * 0.56), 17.0),
      (Offset(size.width * 0.90, size.height * 0.64), 10.0),
    ];
    final diamondPaint = Paint()..color = AppColors.cheese;
    final strokePaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final (center, s) in diamonds) {
      final scaled = s * slideProgress;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(0.45);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: scaled, height: scaled),
        const Radius.circular(3),
      );
      canvas.drawRRect(r, diamondPaint);
      canvas.drawRRect(r, strokePaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _HeroSpeedRibbonPainter oldDelegate) =>
      oldDelegate.slideProgress != slideProgress ||
      oldDelegate.intense != intense;
}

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
        ..strokeWidth = 1.2,
    );
    final hole = Rect.fromCenter(
      center: Offset.zero,
      width: r * 0.62,
      height: r * 0.62,
    );
    canvas.drawRect(
      hole,
      Paint()..color = AppColors.page.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 结算页三联统计卡：错峰弹入 + 正确率跳字 + 100% 全对金印。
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

    Widget buildStatCard({
      required String label,
      required Widget valueWidget,
      required Duration delay,
      bool goldHighlight = false,
      bool showPerfectStamp = false,
    }) {
      final card = Stack(
        clipBehavior: Clip.none,
        children: [
          TactileCard(
            color: goldHighlight ? AppColors.learningBg : AppColors.card,
            borderColor: goldHighlight ? AppColors.mapOrange : AppColors.border,
            shadowColor: goldHighlight
                ? AppColors.mapOrangeShadow.withValues(alpha: 0.35)
                : null,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  valueWidget,
                  const SizedBox(height: 2),
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                ],
              ),
            ),
          ),
          if (showPerfectStamp)
            Positioned(
              top: -8,
              right: -4,
              child: Transform.rotate(
                angle: 0.10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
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
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );

      if (!animate) return Expanded(child: card);
      return Expanded(
        child: SpringEntry(delay: delay, child: card),
      );
    }

    final valueStyle = Theme.of(context).textTheme.headlineSmall;

    return Row(
      children: [
        buildStatCard(
          label: '答题',
          delay: const Duration(milliseconds: 40),
          valueWidget: Text(
            '${result.answered}',
            style: valueStyle?.copyWith(color: scheme.primary),
          ),
        ),
        const SizedBox(width: 12),
        buildStatCard(
          label: '答对',
          delay: const Duration(milliseconds: 100),
          valueWidget: Text(
            '${result.correct}',
            style: valueStyle?.copyWith(color: scheme.secondary),
          ),
        ),
        const SizedBox(width: 12),
        buildStatCard(
          label: '正确率',
          delay: const Duration(milliseconds: 160),
          goldHighlight: isPerfect,
          showPerfectStamp: isPerfect,
          valueWidget: animate && percent > 0
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: percent.toDouble()),
                  duration: const Duration(milliseconds: 480),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return Text(
                      '${value.round()}%',
                      style: valueStyle?.copyWith(
                        color: isPerfect
                            ? AppColors.mapOrangeShadow
                            : scheme.primary,
                      ),
                    );
                  },
                )
              : Text(
                  '$percent%',
                  style: valueStyle?.copyWith(
                    color: isPerfect
                        ? AppColors.mapOrangeShadow
                        : scheme.primary,
                  ),
                ),
        ),
      ],
    );
  }
}
