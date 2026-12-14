import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/sfx_service.dart';
import '../services/study_ledger.dart';
import '../theme/app_theme.dart';
import 'coinny.dart';
import 'tactile.dart';

/// 外圆内方的手绘触感古铜钱图标，延续项目 2px 描边风格。
class CopperCoinIcon extends StatelessWidget {
  final double size;

  const CopperCoinIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _CopperCoinPainter(),
    );
  }
}

class _CopperCoinPainter extends CustomPainter {
  const _CopperCoinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = 9.8 * s;

    // 底部微立体投影。
    canvas.drawCircle(
      center.translate(0, 1.2 * s),
      radius,
      Paint()..color = AppColors.shadow,
    );

    // 铜钱主体圆面。
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = AppColors.cheese,
    );

    // 内圈浅高光环。
    canvas.drawCircle(
      center,
      7.3 * s,
      Paint()
        ..color = AppColors.honey
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * s,
    );

    // 外圈描边。
    final stroke = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(center, radius, stroke);

    // 中央方孔（填奶油底色并描边）。
    final hole = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 6.4 * s, height: 6.4 * s),
      Radius.circular(1.2 * s),
    );
    canvas.drawRRect(hole, Paint()..color = AppColors.page);
    canvas.drawRRect(hole, stroke);
  }

  @override
  bool shouldRepaint(covariant _CopperCoinPainter oldDelegate) => false;
}

/// 结算页通用的铜钱与连胜奖励反馈卡。
class CoinRewardCard extends StatefulWidget {
  final RewardGrant grant;
  final String? milestoneLabel;

  /// 供外部飞币收集动画定位起点的铜钱图标 Key。
  final Key? coinAnchorKey;

  /// 是否在卡片自身跳字期间播放铜钱音效（由飞币收集动画接管音效时可关掉避免重复）。
  final bool playClinks;

  const CoinRewardCard({
    super.key,
    required this.grant,
    this.milestoneLabel,
    this.coinAnchorKey,
    this.playClinks = true,
  });

  @override
  State<CoinRewardCard> createState() => _CoinRewardCardState();
}

class _CoinRewardCardState extends State<CoinRewardCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _started = false;
  bool _clink1 = false;
  bool _clink2 = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final animate = Coinny.shouldAnimate(context);
    if (animate && widget.grant.totalCoins > 0) {
      final controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 520),
      );
      controller.addListener(_onTick);
      _controller = controller;
      controller.forward();
    }
  }

  void _onTick() {
    if (!widget.playClinks) return;
    final v = _controller?.value ?? 1.0;
    if (!_clink1 && v >= 0.18) {
      _clink1 = true;
      SfxService.instance.playCoin(rate: 1.0, volume: 0.72);
    }
    if (!_clink2 && v >= 0.72) {
      _clink2 = true;
      SfxService.instance.playCoin(rate: 1.12, volume: 0.80);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final grant = widget.grant;
    final animate = Coinny.shouldAnimate(context);
    final controller = animate ? _controller : null;
    final tags = <String>[
      if (grant.perfectBonus > 0) '全对 +${grant.perfectBonus}',
      if (grant.milestoneBonus > 0)
        '${widget.milestoneLabel ?? '通关奖励'} +${grant.milestoneBonus}',
    ];

    Widget buildCoinIcon() {
      final icon = KeyedSubtree(
        key: widget.coinAnchorKey,
        child: const CopperCoinIcon(size: 32),
      );
      if (controller == null) {
        return icon;
      }
      return AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = controller.value;
          final pop = 1.0 + 0.24 * math.sin(t * math.pi);
          final flipX = t < 0.55
              ? math.cos((t / 0.55) * math.pi * 2).abs().clamp(0.35, 1.0)
              : 1.0;
          return Transform.scale(
            scaleX: pop * flipX,
            scaleY: pop,
            child: child,
          );
        },
        child: icon,
      );
    }

    Widget buildCoinAmount() {
      final style = Theme.of(
        context,
      ).textTheme.headlineSmall?.copyWith(color: scheme.primary);
      if (controller == null) {
        return Text('+${grant.totalCoins} 铜钱', style: style);
      }
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final curved = Curves.easeOutCubic.transform(controller.value);
          final count = (grant.totalCoins * curved).round();
          return Text('+$count 铜钱', style: style);
        },
      );
    }

    final card = TactileCard(
      color: AppColors.learningBg,
      borderColor: AppColors.border,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          buildCoinIcon(),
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
                    buildCoinAmount(),
                    if (grant.streakAfter > 0)
                      Pill(
                        label: grant.streakExtended
                            ? '连胜 ${grant.streakAfter} 天'
                            : '已打卡 ${grant.streakAfter} 天',
                        icon: Icons.local_fire_department,
                        background: scheme.surfaceContainerLowest,
                        foreground: scheme.primary,
                        iconColor: AppColors.mapOrange,
                        border: AppColors.border.withValues(alpha: 0.4),
                      ),
                  ],
                ),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '基础 +${grant.baseCoins} · ${tags.join(' · ')}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.learningText,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 2),
                  Text(
                    '当前共 ${grant.balanceAfter} 铜钱',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.learningText,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (!animate) return card;
    return SpringEntry(
      delay: const Duration(milliseconds: 90),
      child: card,
    );
  }
}
