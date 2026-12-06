import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/di_zhi.dart';
import 'wu_xing_diagram.dart';

const _ink = Color(0xFF5C3816);
const _brown = Color(0xFF6B3A16);
const _cream = Color(0xFFFFF6DC);
const _night = Color(0xFFC1D6F1);
const _hub = Color(0xFFF6BC12);

/// 从午（正午）起，顺时针。上南下北、左东右西。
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

/// 地支时辰和钟点。外圈十二支和钟点，中间是昼夜表盘。
class DiZhiTimeChart extends StatelessWidget {
  const DiZhiTimeChart({super.key});

  @override
  Widget build(BuildContext context) {
    final spoken = [
      for (final branch in diZhi) '${branch['time']} ${branch['hour']}点',
    ];
    return Semantics(
      container: true,
      label: '地支时辰：${spoken.join('，')}',
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final s = constraints.maxWidth;
            final c = s / 2;
            final outer = s * 0.46;
            final bandInner = outer * 0.70;
            final labelR = (outer + bandInner) / 2;
            final clockR = outer * 0.60;
            final slot = (outer - bandInner) * 0.92;
            return Stack(
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: _ClockPainter()),
                ),
                for (var i = 0; i < _clockwiseFromSouth.length; i++)
                  _label(
                    s: s,
                    cx: c + labelR * math.sin(i * math.pi / 6),
                    cy: c - labelR * math.cos(i * math.pi / 6),
                    slot: slot,
                    name: _clockwiseFromSouth[i],
                    hour: '${_byName[_clockwiseFromSouth[i]]!['hour']}点',
                  ),
                _number(s, c, c - clockR * 0.58, '12'),
                _number(s, c + clockR * 0.58, c, '18'),
                _number(s, c, c + clockR * 0.58, '0'),
                _number(s, c - clockR * 0.58, c, '6'),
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
    required String hour,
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
                fontSize: s * 0.052,
                height: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: s * 0.008),
            Text(
              hour,
              style: TextStyle(
                color: _ink,
                fontSize: s * 0.030,
                height: 1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _number(double s, double cx, double cy, String text) {
    final slot = s * 0.09;
    return Positioned(
      left: cx - slot / 2,
      top: cy - slot / 2,
      width: slot,
      height: slot,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: TextStyle(
            color: _ink,
            fontSize: s * 0.055,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ClockPainter extends CustomPainter {
  const _ClockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final outer = s * 0.46;
    final bandInner = outer * 0.70;
    final clockR = outer * 0.60;
    final stroke = Paint()
      ..color = _brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.012
      ..strokeCap = StrokeCap.round;
    final tick = Paint()
      ..color = _brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.008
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
    canvas.drawCircle(c, clockR, Paint()..color = _cream);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy)
        ..arcTo(Rect.fromCircle(center: c, radius: clockR), 0, math.pi, false)
        ..close(),
      Paint()..color = _night,
    );
    canvas.drawCircle(c, outer, stroke);
    canvas.drawCircle(c, bandInner, stroke);
    canvas.drawCircle(c, clockR, stroke);
    for (var i = 0; i < 12; i++) {
      _spoke(canvas, c, bandInner, outer, (i - 0.5) * math.pi / 6, stroke);
      // 12、6、18、0 四个钟点自己占着正位，刻度会贴成一根横杠。
      if (i % 3 != 0) {
        _spoke(canvas, c, clockR * 0.82, clockR * 0.94, i * math.pi / 6, tick);
      }
    }
    _hand(canvas, c, 305 * math.pi / 180, clockR * 0.52, s * 0.014);
    _hand(canvas, c, 55 * math.pi / 180, clockR * 0.36, s * 0.012);
    canvas.drawCircle(c, s * 0.024, Paint()..color = _brown);
    canvas.drawCircle(c, s * 0.015, Paint()..color = _hub);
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

  void _hand(
    Canvas canvas,
    Offset c,
    double theta,
    double length,
    double width,
  ) {
    final tip = Offset(
      c.dx + length * math.sin(theta),
      c.dy - length * math.cos(theta),
    );
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = _brown
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ClockPainter oldDelegate) => false;
}
