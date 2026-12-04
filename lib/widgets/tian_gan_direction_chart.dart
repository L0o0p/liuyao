import 'package:flutter/material.dart';

import 'wu_xing_diagram.dart';

/// 天干方位。上南下北、左东右西，戊己居中。图标用五行图里的那一套。
class TianGanDirectionChart extends StatelessWidget {
  const TianGanDirectionChart({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '天干方位：甲乙东，丙丁南，戊己中，庚辛西，壬癸北',
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final s = constraints.maxWidth;
            final r = s * 0.132;
            return Stack(
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: _RosePainter()),
                ),
                for (final badge in _badges)
                  Positioned(
                    left: badge.x * s - r,
                    top: badge.y * s - r,
                    width: r * 2,
                    height: r * 2,
                    child: _Badge(badge: badge),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BadgeData {
  final String direction;
  final String stems;
  final WuXingElement element;
  final double x;
  final double y;

  const _BadgeData({
    required this.direction,
    required this.stems,
    required this.element,
    required this.x,
    required this.y,
  });
}

const _brown = Color(0xFF6B3A16);
const _ink = Color(0xFF5C3816);

const _badges = [
  _BadgeData(
    direction: '南',
    stems: '丙丁',
    element: WuXingElement.fire,
    x: 0.50,
    y: 0.148,
  ),
  _BadgeData(
    direction: '东',
    stems: '甲乙',
    element: WuXingElement.wood,
    x: 0.148,
    y: 0.50,
  ),
  _BadgeData(
    direction: '中',
    stems: '戊己',
    element: WuXingElement.earth,
    x: 0.50,
    y: 0.50,
  ),
  _BadgeData(
    direction: '西',
    stems: '庚辛',
    element: WuXingElement.metal,
    x: 0.852,
    y: 0.50,
  ),
  _BadgeData(
    direction: '北',
    stems: '壬癸',
    element: WuXingElement.water,
    x: 0.50,
    y: 0.852,
  ),
];

class _Badge extends StatelessWidget {
  final _BadgeData badge;

  const _Badge({required this.badge});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final d = constraints.maxWidth;
        final direction = TextStyle(
          color: _ink,
          fontSize: d * 0.13,
          height: 1,
          fontWeight: FontWeight.w800,
        );
        final stems = TextStyle(
          color: _ink,
          fontSize: d * 0.2,
          height: 1,
          fontWeight: FontWeight.w800,
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: WuXingGlyph.faceOf(badge.element),
            border: Border.all(color: _brown, width: d * 0.032),
          ),
          child: Padding(
            padding: EdgeInsets.all(d * 0.1),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(badge.direction, style: direction),
                  SizedBox(height: d * 0.03),
                  Text(badge.stems, style: stems),
                  SizedBox(height: d * 0.02),
                  SizedBox(
                    width: d * 0.4,
                    height: d * 0.34,
                    child: ExcludeSemantics(child: WuXingGlyph(badge.element)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RosePainter extends CustomPainter {
  const _RosePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final s = size.width;
    final fill = Paint()..color = const Color(0xFFFFFBEF);
    final outer = s * 0.30;
    canvas.drawCircle(c, outer, fill);
    final line = Paint()
      ..color = _brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.016
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, outer, line);
    canvas.drawLine(
      Offset(c.dx, c.dy - outer),
      Offset(c.dx, c.dy + outer),
      line,
    );
    canvas.drawLine(
      Offset(c.dx - outer, c.dy),
      Offset(c.dx + outer, c.dy),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant _RosePainter oldDelegate) => false;
}
