import 'package:flutter/material.dart';

import 'wu_xing_diagram.dart';

/// 地支方位。上南下北、左东右西。四正各一支，四角各两支。
class DiZhiDirectionChart extends StatelessWidget {
  const DiZhiDirectionChart({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '地支方位：子北，午南，卯东，酉西；丑寅东北，辰巳东南，未申西南，戌亥西北',
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final s = constraints.maxWidth;
            final r = s * 0.108;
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
  final String branches;
  final Color face;
  final WuXingElement? element;
  final double x;
  final double y;

  const _BadgeData({
    required this.direction,
    required this.branches,
    required this.face,
    required this.x,
    required this.y,
    this.element,
  });
}

const _brown = Color(0xFF6B3A16);
const _ink = Color(0xFF5C3816);
const _corner = Color(0xFFF4E4C4);

const _arm = 0.33;
const _diag = _arm * 0.7071;

const _badges = [
  _BadgeData(
    direction: '南',
    branches: '午',
    face: Color(0xFFEE6A58),
    element: WuXingElement.fire,
    x: 0.50,
    y: 0.50 - _arm,
  ),
  _BadgeData(
    direction: '北',
    branches: '子',
    face: Color(0xFF6BB5E2),
    element: WuXingElement.water,
    x: 0.50,
    y: 0.50 + _arm,
  ),
  _BadgeData(
    direction: '东',
    branches: '卯',
    face: Color(0xFF6FA95B),
    element: WuXingElement.wood,
    x: 0.50 - _arm,
    y: 0.50,
  ),
  _BadgeData(
    direction: '西',
    branches: '酉',
    face: Color(0xFFE5DFCE),
    element: WuXingElement.metal,
    x: 0.50 + _arm,
    y: 0.50,
  ),
  _BadgeData(
    direction: '东南',
    branches: '辰巳',
    face: _corner,
    x: 0.50 - _diag,
    y: 0.50 - _diag,
  ),
  _BadgeData(
    direction: '东北',
    branches: '丑寅',
    face: _corner,
    x: 0.50 - _diag,
    y: 0.50 + _diag,
  ),
  _BadgeData(
    direction: '西南',
    branches: '未申',
    face: _corner,
    x: 0.50 + _diag,
    y: 0.50 - _diag,
  ),
  _BadgeData(
    direction: '西北',
    branches: '戌亥',
    face: _corner,
    x: 0.50 + _diag,
    y: 0.50 + _diag,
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
          fontSize: d * (badge.direction.length > 1 ? 0.16 : 0.15),
          height: 1,
          fontWeight: FontWeight.w800,
        );
        final branches = TextStyle(
          color: _ink,
          fontSize: d * (badge.branches.length > 1 ? 0.2 : 0.24),
          height: 1,
          fontWeight: FontWeight.w800,
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: badge.face,
            border: Border.all(color: _brown, width: d * 0.035),
          ),
          child: Padding(
            padding: EdgeInsets.all(d * 0.1),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(badge.direction, style: direction),
                  SizedBox(height: d * 0.04),
                  Text(badge.branches, style: branches),
                  if (badge.element != null) ...[
                    SizedBox(height: d * 0.03),
                    SizedBox(
                      width: d * 0.38,
                      height: d * 0.32,
                      child: ExcludeSemantics(
                        child: WuXingGlyph(badge.element!),
                      ),
                    ),
                  ],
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
    final outer = size.width * _arm;
    canvas.drawCircle(c, outer, Paint()..color = const Color(0xFFFFFBEF));
    final line = Paint()
      ..color = _brown
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.016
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
