import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yao_gua.dart';
import '../theme/app_theme.dart';

/// 铜钱四种结果的阴阳鱼图标，延续 [CopperCoinIcon] 的 2px 描边、实色底影手绘风。
///
/// - 芝士黄是阳鱼，棕褐是阴鱼。阳鱼占的面积就是背面数 / 3：
///   少阳一背 → 阳鱼 1/3，少阴两背 → 阳鱼 2/3。
/// - 老阳、老阴阳到头、阴到头：整面一色，只留一颗对方的鱼眼（阳极生阴、阴极生阳），
///   外面再加两道旋转的笔触，表示动爻、要变。
class YaoGuaFishIcon extends StatelessWidget {
  final YaoGuaOutcome outcome;
  final double size;

  const YaoGuaFishIcon({super.key, required this.outcome, this.size = 24});

  /// 选项是四种结果之一时返回图标，否则返回 null。
  static YaoGuaFishIcon? forOption(String option, {double size = 24}) {
    final outcome = yaoGuaOutcomeOf(option);
    if (outcome == null) return null;
    return YaoGuaFishIcon(outcome: outcome, size: size);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: outcome.name,
      excludeSemantics: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _YaoGuaFishPainter(
          yangShare: outcome.backs / 3,
          moving: outcome.role == '动爻',
        ),
      ),
    );
  }
}

class _YaoGuaFishPainter extends CustomPainter {
  /// 阳鱼占整圆的比例，0~1。
  final double yangShare;
  final bool moving;

  const _YaoGuaFishPainter({required this.yangShare, required this.moving});

  static const _yin = AppColors.stageReadingEdge;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final c = Offset(size.width / 2, size.height / 2);
    final r = 8.4 * s;

    final stroke = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 底部微立体投影。
    canvas.drawCircle(
      c.translate(0, 1.6 * s),
      r,
      Paint()..color = AppColors.shadow,
    );

    // 阴鱼铺底。用赭石而不是描边色，阴鱼才不会和外圈糊成一片。
    canvas.drawCircle(c, r, Paint()..color = _yin);

    // S 形分界由上下两个半圆组成，半径 r1 + r2 = r。
    // 阳鱼面积占比 f = 1/2 + (r1 - r2) / 2r，反推 r1、r2。
    final diff = (2 * yangShare - 1) * r;
    final r1 = (r + diff) / 2; // 阳鱼头（上）
    final r2 = (r - diff) / 2; // 阴鱼头（下）
    final top = c.translate(0, -r);
    final yangHead = c.translate(0, -r + r1);
    final yinHead = c.translate(0, r - r2);

    final yang = Path()
      ..moveTo(top.dx, top.dy)
      // 外圆左半：上 → 左 → 下。
      ..arcTo(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        -math.pi,
        false,
      );
    if (r2 > 0.01) {
      // 阴鱼头向左鼓：下 → 左 → 中。
      yang.arcTo(
        Rect.fromCircle(center: yinHead, radius: r2),
        math.pi / 2,
        math.pi,
        false,
      );
    }
    if (r1 > 0.01) {
      // 阳鱼头向右鼓：中 → 右 → 上。
      yang.arcTo(
        Rect.fromCircle(center: yangHead, radius: r1),
        math.pi / 2,
        -math.pi,
        false,
      );
    }
    yang.close();
    canvas.drawPath(yang, Paint()..color = AppColors.cheese);

    // 阳鱼身上的浅高光，和铜钱内圈的蜂蜜色一致。
    if (r1 > 0.01) {
      canvas.save();
      canvas.clipPath(yang);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 2.2 * s),
        math.pi * 1.05,
        math.pi * 0.4,
        false,
        Paint()
          ..color = AppColors.page.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 * s
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    // 鱼眼：阳鱼里一颗阴眼，阴鱼里一颗阳眼，大小跟着鱼头走。
    double eye(double head) =>
        math.max(1.3 * s, math.min(head * 0.32, 2.0 * s));
    if (r1 > 0.01) {
      canvas.drawCircle(yangHead, eye(r1), Paint()..color = AppColors.border);
    }
    if (r2 > 0.01) {
      final e = eye(r2);
      canvas.drawCircle(yinHead, e, Paint()..color = AppColors.page);
      canvas.drawCircle(
        yinHead,
        e,
        Paint()
          ..color = AppColors.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8 * s,
      );
    }

    // 分界线描一笔，让少阴少阳的 S 形更清楚。
    if (r1 > 0.01 && r2 > 0.01) {
      final divider = Path()
        ..moveTo(top.dx, top.dy)
        ..arcTo(
          Rect.fromCircle(center: yangHead, radius: r1),
          -math.pi / 2,
          math.pi,
          false,
        )
        ..arcTo(
          Rect.fromCircle(center: yinHead, radius: r2),
          -math.pi / 2,
          -math.pi,
          false,
        );
      canvas.drawPath(divider, stroke..strokeWidth = 1.2 * s);
      stroke.strokeWidth = 2.0 * s;
    }

    // 外圈描边。
    canvas.drawCircle(c, r, stroke);

    // 动爻：右上、左下两道旋转笔触。
    if (moving) {
      final swoosh = Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round;
      final ring = Rect.fromCircle(center: c, radius: r + 2.6 * s);
      canvas.drawArc(ring, -math.pi * 0.42, math.pi * 0.3, false, swoosh);
      canvas.drawArc(ring, math.pi * 0.58, math.pi * 0.3, false, swoosh);
    }
  }

  @override
  bool shouldRepaint(covariant _YaoGuaFishPainter old) =>
      old.yangShare != yangShare || old.moving != moving;
}
