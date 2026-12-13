import 'package:flutter/material.dart';

import '../services/study_ledger.dart';
import '../theme/app_theme.dart';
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
class CoinRewardCard extends StatelessWidget {
  final RewardGrant grant;
  final String? milestoneLabel;

  const CoinRewardCard({
    super.key,
    required this.grant,
    this.milestoneLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tags = <String>[
      if (grant.perfectBonus > 0) '全对 +${grant.perfectBonus}',
      if (grant.milestoneBonus > 0)
        '${milestoneLabel ?? '通关奖励'} +${grant.milestoneBonus}',
    ];

    return SpringEntry(
      delay: const Duration(milliseconds: 90),
      child: TactileCard(
        color: AppColors.learningBg,
        borderColor: AppColors.border,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const CopperCoinIcon(size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '+${grant.totalCoins} 铜钱',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(color: scheme.primary),
                      ),
                      if (grant.streakAfter > 0) ...[
                        const SizedBox(width: 8),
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
      ),
    );
  }
}
