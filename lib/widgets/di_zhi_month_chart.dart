import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/di_zhi.dart';
import 'wu_xing_diagram.dart';

const _ink = Color(0xFF5C3816);
const _brown = Color(0xFF6B3A16);
const _cream = Color(0xFFFFFBEF);

/// 从午（正南）起，顺时针。上南下北、左东右西。
const _clockwiseFromSouth = [
  '午',
  '未',
  '申',
  '酉',
  '戌',
  '亥',
  '子',
  '丑',
  '寅',
  '卯',
  '辰',
  '巳',
];

const _seasons = [
  ('夏', WuXingElement.fire),
  ('秋', WuXingElement.earth),
  ('冬', WuXingElement.water),
  ('春', WuXingElement.wood),
];

final Map<String, Map<String, String>> _byName = {
  for (final branch in diZhi) branch['name']!: branch,
};

WuXingElement _elementOf(String branch) {
  return switch (_byName[branch]!['wuXing']) {
    '木' => WuXingElement.wood,
    '火' => WuXingElement.fire,
    '土' => WuXingElement.earth,
    '金' => WuXingElement.metal,
    '水' => WuXingElement.water,
    _ => throw StateError('地支 $branch 没有五行'),
  };
}

/// 地支月份。外圈十二支和月份，内圈春夏秋冬。上南下北、左东右西。
class DiZhiMonthChart extends StatelessWidget {
  const DiZhiMonthChart({super.key});

  @override
  Widget build(BuildContext context) {
    final months = [
      for (final name in _clockwiseFromSouth) '$name${_byName[name]!['month']}',
    ];
    return Semantics(
      container: true,
      label: '地支月份：${months.join('，')}',
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final s = constraints.maxWidth;
            final c = s / 2;
            final outer = s * 0.40;
            final bandInner = outer * 0.62;
            final labelR = (outer + bandInner) / 2;
            final seasonR = outer * 0.50;
            final seasonLabelR = seasonR * 0.55;
            final slot = s * 0.15;
            return Stack(
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: _MonthWheelPainter()),
                ),
                for (var i = 0; i < _clockwiseFromSouth.length; i++)
                  _label(
                    s: s,
                    cx: c + labelR * math.sin(i * math.pi / 6),
                    cy: c - labelR * math.cos(i * math.pi / 6),
                    slot: slot,
                    name: _clockwiseFromSouth[i],
                    month: _byName[_clockwiseFromSouth[i]]!['month']!,
                  ),
                for (var i = 0; i < _seasons.length; i++)
                  _season(
                    s: s,
                    cx: c + seasonLabelR * math.sin(i * math.pi / 2),
                    cy: c - seasonLabelR * math.cos(i * math.pi / 2),
                    slot: seasonR * 0.72,
                    name: _seasons[i].$1,
                  ),
                _direction(s, c - outer - s * 0.05, c, '东'),
                _direction(s, c + outer + s * 0.05, c, '西'),
                _direction(s, c, c - outer - s * 0.05, '南'),
                _direction(s, c, c + outer + s * 0.05, '北'),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _label({
    required double s,
    required double cx,
    required double cy,
    required double slot,
    required String name,
    required String month,
  }) {
    return Positioned(
      left: cx - slot / 2,
      top: cy - slot / 2,
      width: slot,
      height: slot,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: TextStyle(
                color: _ink,
                fontSize: s * 0.058,
                height: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: s * 0.006),
            Text(
              month,
              style: TextStyle(
                color: _ink,
                fontSize: s * 0.036,
                height: 1.05,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _season({
    required double s,
    required double cx,
    required double cy,
    required double slot,
    required String name,
  }) {
    return Positioned(
      left: cx - slot / 2,
      top: cy - slot / 2,
      width: slot,
      height: slot,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          name,
          style: TextStyle(
            color: _ink,
            fontSize: s * 0.072,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _direction(double s, double cx, double cy, String name) {
    final slot = s * 0.08;
    return Positioned(
      left: cx - slot / 2,
      top: cy - slot / 2,
      width: slot,
      height: slot,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          name,
          style: TextStyle(
            color: _ink,
            fontSize: s * 0.05,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _MonthWheelPainter extends CustomPainter {
  const _MonthWheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final outer = s * 0.40;
    final bandInner = outer * 0.62;
    final seasonR = outer * 0.50;
    final stroke = Paint()
      ..color = _brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.012
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < _clockwiseFromSouth.length; i++) {
      _wedge(
        canvas,
        c,
        outer,
        (i - 0.5) * math.pi / 6,
        math.pi / 6,
        WuXingGlyph.faceOf(_elementOf(_clockwiseFromSouth[i])),
      );
    }
    canvas.drawCircle(c, bandInner, Paint()..color = _cream);
    for (var i = 0; i < _seasons.length; i++) {
      _wedge(
        canvas,
        c,
        seasonR,
        (i - 0.5) * math.pi / 2,
        math.pi / 2,
        WuXingGlyph.faceOf(_seasons[i].$2),
      );
    }
    canvas.drawCircle(c, outer, stroke);
    canvas.drawCircle(c, bandInner, stroke);
    canvas.drawCircle(c, seasonR, stroke);
    for (var i = 0; i < 12; i++) {
      _spoke(canvas, c, bandInner, outer, (i - 0.5) * math.pi / 6, stroke);
    }
    for (var i = 0; i < 4; i++) {
      _spoke(canvas, c, 0, seasonR, (i - 0.5) * math.pi / 2, stroke);
    }
  }

  void _wedge(
    Canvas canvas,
    Offset c,
    double radius,
    double theta,
    double sweep,
    Color color,
  ) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy)
        ..arcTo(
          Rect.fromCircle(center: c, radius: radius),
          theta - math.pi / 2,
          sweep,
          false,
        )
        ..close(),
      Paint()..color = color,
    );
  }

  void _spoke(
    Canvas canvas,
    Offset c,
    double r0,
    double r1,
    double theta,
    Paint paint,
  ) {
    Offset at(double r) =>
        Offset(c.dx + r * math.sin(theta), c.dy - r * math.cos(theta));
    canvas.drawLine(at(r0), at(r1), paint);
  }

  @override
  bool shouldRepaint(covariant _MonthWheelPainter oldDelegate) => false;
}
