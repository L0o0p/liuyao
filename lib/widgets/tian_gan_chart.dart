import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 天干的阴阳和五行取象。阳干外放刚强，阴干内敛柔和，同一行是一对。
///
/// [stems] 只画这些天干所在的行；空着画全部十干。
class TianGanYinYangChart extends StatelessWidget {
  final Set<String> stems;

  const TianGanYinYangChart({super.key, this.stems = const {}});

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final row in _rows)
        if (stems.isEmpty ||
            stems.contains(row.yang.name) ||
            stems.contains(row.yin.name))
          row,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(
              child: _PolarityPill(
                color: Color(0xFFE0923A),
                label: '阳 (Yang) · 外放、刚强',
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _PolarityPill(
                color: Color(0xFF7DAA62),
                label: '阴 (Yin) · 内敛、柔和',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _ElementRow(row: rows[i]),
        ],
      ],
    );
  }
}

class _PolarityPill extends StatelessWidget {
  final Color color;
  final String label;

  const _PolarityPill({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            height: 1.1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ElementRow extends StatelessWidget {
  final _Row row;

  const _ElementRow({required this.row});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF3),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              ColoredBox(
                color: row.face,
                child: SizedBox(
                  width: 56,
                  child: Center(
                    child: Text(
                      row.element,
                      style: const TextStyle(
                        color: Color(0xFF3D2914),
                        fontSize: 26,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _StemSide(row: row, stem: row.yang),
              ),
              Center(
                child: Container(
                  width: 2,
                  height: 36,
                  color: row.ink.withValues(alpha: 0.45),
                ),
              ),
              Expanded(
                child: _StemSide(row: row, stem: row.yin),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StemSide extends StatelessWidget {
  final _Row row;
  final _Stem stem;

  const _StemSide({required this.row, required this.stem});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          CustomPaint(
            size: const Size(30, 30),
            painter: _MarkPainter(stem.mark, row.face, row.ink),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stem.name,
                  style: TextStyle(
                    color: row.ink,
                    fontSize: 22,
                    height: 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  stem.image,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8A7568),
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _Mark {
  tree,
  vine,
  sun,
  candle,
  mountain,
  sprout,
  sword,
  jewel,
  wave,
  rain,
}

class _Stem {
  final String name;
  final String image;
  final _Mark mark;

  const _Stem(this.name, this.image, this.mark);
}

class _Row {
  final String element;
  final Color face;
  final Color ink;
  final _Stem yang;
  final _Stem yin;

  const _Row(this.element, this.face, this.ink, this.yang, this.yin);
}

const _rows = [
  _Row(
    '木',
    Color(0xFF6FB45C),
    Color(0xFF2E7A34),
    _Stem('甲', '参天大树', _Mark.tree),
    _Stem('乙', '花草藤蔓', _Mark.vine),
  ),
  _Row(
    '火',
    Color(0xFFFC6048),
    Color(0xFFD23B28),
    _Stem('丙', '太阳之火', _Mark.sun),
    _Stem('丁', '灯烛之火', _Mark.candle),
  ),
  _Row(
    '土',
    Color(0xFFFCC424),
    Color(0xFFB8860B),
    _Stem('戊', '高山岩石', _Mark.mountain),
    _Stem('己', '田园泥土', _Mark.sprout),
  ),
  _Row(
    '金',
    Color(0xFFE4DCC8),
    Color(0xFF8A6840),
    _Stem('庚', '刀剑矿铁', _Mark.sword),
    _Stem('辛', '珠宝首饰', _Mark.jewel),
  ),
  _Row(
    '水',
    Color(0xFF50B8E4),
    Color(0xFF1A86B0),
    _Stem('壬', '江河湖海', _Mark.wave),
    _Stem('癸', '雨露云雾', _Mark.rain),
  ),
];

class _MarkPainter extends CustomPainter {
  final _Mark mark;
  final Color face;
  final Color ink;

  const _MarkPainter(this.mark, this.face, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32;
    canvas.scale(s);
    final fill = Paint()..color = face;
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final solid = Paint()..color = ink;
    switch (mark) {
      case _Mark.tree:
        canvas.drawCircle(const Offset(16, 13), 8, fill);
        canvas.drawCircle(const Offset(16, 13), 8, line);
        canvas.drawLine(const Offset(16, 18), const Offset(16, 29), line);
        canvas.drawLine(const Offset(16, 22), const Offset(11, 18), line);
        canvas.drawLine(const Offset(16, 24), const Offset(22, 19), line);
      case _Mark.vine:
        final stem = Path()
          ..moveTo(8, 28)
          ..cubicTo(10, 18, 18, 20, 20, 12);
        canvas.drawPath(stem, line);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(11, 18), width: 8, height: 5),
          fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(11, 18), width: 8, height: 5),
          line,
        );
        canvas.drawCircle(const Offset(22, 9), 4.5, fill);
        canvas.drawCircle(const Offset(22, 9), 4.5, line);
        canvas.drawCircle(const Offset(22, 9), 1.6, solid);
      case _Mark.sun:
        canvas.drawCircle(const Offset(16, 16), 6, fill);
        canvas.drawCircle(const Offset(16, 16), 6, line);
        for (final end in const [
          Offset(16, 4),
          Offset(16, 28),
          Offset(4, 16),
          Offset(28, 16),
          Offset(7.5, 7.5),
          Offset(24.5, 7.5),
          Offset(7.5, 24.5),
          Offset(24.5, 24.5),
        ]) {
          final dx = end.dx - 16;
          final dy = end.dy - 16;
          final len = math.sqrt(dx * dx + dy * dy);
          canvas.drawLine(
            Offset(16 + dx / len * 8, 16 + dy / len * 8),
            end,
            line,
          );
        }
      case _Mark.candle:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(12, 12, 8, 14),
            const Radius.circular(2),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(12, 12, 8, 14),
            const Radius.circular(2),
          ),
          line,
        );
        canvas.drawLine(const Offset(10, 27), const Offset(22, 27), line);
        final flame = Path()
          ..moveTo(16, 3)
          ..quadraticBezierTo(21, 9, 16, 13)
          ..quadraticBezierTo(11, 9, 16, 3);
        canvas.drawPath(flame, solid);
      case _Mark.mountain:
        final hills = Path()
          ..moveTo(2, 27)
          ..lineTo(11, 10)
          ..lineTo(16, 18)
          ..lineTo(22, 8)
          ..lineTo(30, 27)
          ..close();
        canvas.drawPath(hills, fill);
        canvas.drawPath(hills, line);
      case _Mark.sprout:
        canvas.drawOval(const Rect.fromLTWH(6, 22, 20, 8), fill);
        canvas.drawOval(const Rect.fromLTWH(6, 22, 20, 8), line);
        canvas.drawLine(const Offset(16, 23), const Offset(16, 12), line);
        final leaf = Path()
          ..moveTo(16, 16)
          ..quadraticBezierTo(8, 12, 9, 8)
          ..quadraticBezierTo(15, 10, 16, 16);
        canvas.drawPath(leaf, fill);
        canvas.drawPath(leaf, line);
        final leaf2 = Path()
          ..moveTo(16, 18)
          ..quadraticBezierTo(24, 14, 24, 10)
          ..quadraticBezierTo(18, 12, 16, 18);
        canvas.drawPath(leaf2, fill);
        canvas.drawPath(leaf2, line);
      case _Mark.sword:
        final blade = Path()
          ..moveTo(18, 3)
          ..lineTo(23, 8)
          ..lineTo(12, 22)
          ..lineTo(8, 18)
          ..close();
        canvas.drawPath(blade, fill);
        canvas.drawPath(blade, line);
        canvas.drawLine(const Offset(11, 21), const Offset(6, 27), line);
        canvas.drawLine(const Offset(8, 19), const Offset(14, 25), line);
      case _Mark.jewel:
        canvas.drawCircle(const Offset(16, 19), 7, fill);
        canvas.drawCircle(const Offset(16, 19), 7, line);
        canvas.drawCircle(const Offset(16, 19), 3.5, line);
        final gem = Path()
          ..moveTo(16, 3)
          ..lineTo(21, 8)
          ..lineTo(16, 13)
          ..lineTo(11, 8)
          ..close();
        canvas.drawPath(gem, fill);
        canvas.drawPath(gem, line);
      case _Mark.wave:
        final wave = Path()
          ..moveTo(3, 14)
          ..quadraticBezierTo(8, 8, 13, 14)
          ..quadraticBezierTo(18, 20, 23, 14)
          ..quadraticBezierTo(27, 10, 30, 13)
          ..lineTo(30, 20)
          ..quadraticBezierTo(24, 26, 18, 20)
          ..quadraticBezierTo(12, 14, 7, 20)
          ..quadraticBezierTo(4, 23, 3, 21)
          ..close();
        canvas.drawPath(wave, fill);
        canvas.drawPath(wave, line);
        canvas.drawLine(const Offset(4, 26), const Offset(12, 26), line);
        canvas.drawLine(const Offset(16, 27), const Offset(28, 27), line);
      case _Mark.rain:
        final cloud = Path()
          ..moveTo(10, 16)
          ..cubicTo(8, 8, 18, 6, 20, 11)
          ..cubicTo(26, 8, 30, 14, 25, 17)
          ..lineTo(10, 17)
          ..close();
        canvas.drawPath(cloud, fill);
        canvas.drawPath(cloud, line);
        canvas.drawLine(const Offset(12, 21), const Offset(10, 27), line);
        canvas.drawLine(const Offset(18, 21), const Offset(16, 28), line);
        canvas.drawLine(const Offset(24, 21), const Offset(22, 26), line);
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) =>
      oldDelegate.mark != mark ||
      oldDelegate.face != face ||
      oldDelegate.ink != ink;
}
