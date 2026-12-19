import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 五行相生 / 相克图。几何和配色跟官网 website/app/components/wuxing 同一份设计，改一边要同步另一边。
///
/// 圆章、图标、箭头是一张 1024×1024 的 SVG；汉字和中间的胶囊用 Flutter 文字叠在上面，
/// 这样中文走系统字体，不依赖 SVG 的文字渲染。
enum WuXingRelation { sheng, ke }

class WuXingDiagram extends StatelessWidget {
  final WuXingRelation relation;

  const WuXingDiagram({super.key, required this.relation});

  @override
  Widget build(BuildContext context) {
    final variant = _variants[relation]!;
    return Semantics(
      image: true,
      label: variant.semantics,
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final s = constraints.maxWidth / _canvas;
              return Stack(
                children: [
                  Positioned.fill(child: SvgPicture.string(variant.svg)),
                  for (final element in _WuXing.values) _label(element, s),
                  Positioned(
                    left: 386 * s,
                    top: 448 * s,
                    width: 252 * s,
                    height: 128 * s,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        shape: StadiumBorder(
                          side: BorderSide(color: variant.ring, width: 5 * s),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          variant.label,
                          style: TextStyle(
                            fontSize: 78 * s,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _label(_WuXing element, double s) {
    final c = _node(element);
    return Positioned(
      left: (c.x - 60) * s,
      top: (c.y + _charCenter - 40) * s,
      width: 120 * s,
      height: 80 * s,
      child: Center(
        child: Text(
          element.hanzi,
          style: TextStyle(
            fontSize: _charSize * s,
            height: 1,
            fontWeight: FontWeight.w800,
            color: element.charColor,
          ),
        ),
      ),
    );
  }
}

const _canvas = 1024.0;

const _ink = Color(0xFF5B3A1F);
const _cream = '#FBF1DC';
const _inkHex = '#5B3A1F';

/// 五行图标用哪一行。和 [WuXingGlyph] 一起给方位盘这类图复用。
enum WuXingElement { wood, fire, earth, metal, water }

/// 五行图标，和相生相克图里的是同一套。镂空用的是本行底色，要放在同色圆底上。
class WuXingGlyph extends StatelessWidget {
  final WuXingElement element;

  const WuXingGlyph(this.element, {super.key});

  static Color faceOf(WuXingElement element) {
    final rgb = int.parse(_elementOf[element]!.face.substring(1), radix: 16);
    return Color(0xFF000000 | rgb);
  }

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">'
      '${_glyph(_elementOf[element]!)}</svg>',
    );
  }
}

const _elementOf = {
  WuXingElement.wood: _WuXing.wood,
  WuXingElement.fire: _WuXing.fire,
  WuXingElement.earth: _WuXing.earth,
  WuXingElement.metal: _WuXing.metal,
  WuXingElement.water: _WuXing.water,
};

enum _WuXing {
  fire('火', '#EE6A58', Color(0xFFFBF1DC), -90),
  earth('土', '#F5C24F', _ink, -18),
  metal('金', '#E5DFCE', _ink, 54),
  water('水', '#6BB5E2', Color(0xFFFBF1DC), 126),
  wood('木', '#6FA95B', Color(0xFFFBF1DC), 198);

  /// 汉字、圆底色、字色、在圆周上的角度（正右为 0°，顺时针）。
  const _WuXing(this.hanzi, this.face, this.charColor, this.angle);
  final String hanzi;
  final String face;
  final Color charColor;
  final double angle;
}

const _sheng = [
  (_WuXing.wood, _WuXing.fire),
  (_WuXing.fire, _WuXing.earth),
  (_WuXing.earth, _WuXing.metal),
  (_WuXing.metal, _WuXing.water),
  (_WuXing.water, _WuXing.wood),
];

const _ke = [
  (_WuXing.wood, _WuXing.earth),
  (_WuXing.earth, _WuXing.water),
  (_WuXing.water, _WuXing.fire),
  (_WuXing.fire, _WuXing.metal),
  (_WuXing.metal, _WuXing.wood),
];

class _Variant {
  final String label;
  final String semantics;
  final Color ring;
  final String svg;

  const _Variant(this.label, this.semantics, this.ring, this.svg);
}

final _variants = {
  WuXingRelation.sheng: _Variant(
    '相生',
    '五行相生：木生火，火生土，土生金，金生水，水生木',
    const Color(0xFF86BC74),
    _diagramSvg('#7BB466', [for (final (a, b) in _sheng) _arcArrow(a, b)]),
  ),
  WuXingRelation.ke: _Variant(
    '相克',
    '五行相克：木克土，土克水，水克火，火克金，金克木',
    const Color(0xFFE0533F),
    _diagramSvg('#E0533F', [for (final (a, b) in _ke) _lineArrow(a, b)]),
  ),
};

// ---- 几何 ----

const _center = (x: 512.0, y: 535.0);
const _nodeRadius = 345.0;
const _badgeRadius = 112.0;

/// 圆内「图标 + 字」作为一组垂直居中：图标最高 106，间距 16，字高 56，整组 178。
const _glyphBox = 144.0;
const _iconHeight = 106.0;
const _gap = 16.0;
const _charSize = 60.0;
const _groupTop = -(_iconHeight + _gap + 56) / 2;
const _iconCenter = _groupTop + _iconHeight / 2;
const _charCenter = _groupTop + _iconHeight + _gap + 28;

({double x, double y}) _point(double r, double deg) {
  final rad = deg * math.pi / 180;
  return (x: _center.x + r * math.cos(rad), y: _center.y + r * math.sin(rad));
}

({double x, double y}) _node(_WuXing e) => _point(_nodeRadius, e.angle);

String _fmt(({double x, double y}) p) =>
    '${p.x.toStringAsFixed(1)} ${p.y.toStringAsFixed(1)}';

/// 相生：沿外圈顺时针的弧形粗箭头，箭尾从起点圆章底下伸出来。
String _arcArrow(_WuXing from, _WuXing to) {
  const r = 392.0;
  const shaft = 22.0;
  const head = 48.0;
  final start = from.angle + 11;
  var tip = to.angle - 20;
  if (tip < start) tip += 360;
  final base = tip - 11;
  const outer = r + shaft;
  const inner = r - shaft;
  return 'M${_fmt(_point(outer, start))}'
      'A$outer $outer 0 0 1 ${_fmt(_point(outer, base))}'
      'L${_fmt(_point(r + head, base))}'
      'L${_fmt(_point(r, tip))}'
      'L${_fmt(_point(r - head, base))}'
      'L${_fmt(_point(inner, base))}'
      'A$inner $inner 0 0 0 ${_fmt(_point(inner, start))}Z';
}

/// 相克：两个圆章之间的直箭头，箭尾藏在起点圆章底下，箭尖停在终点圆章描边外。
String _lineArrow(_WuXing from, _WuXing to) {
  final a = _node(from);
  final b = _node(to);
  final len = math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
  final ux = (b.x - a.x) / len;
  final uy = (b.y - a.y) / len;
  const shaft = 13.0;
  const head = 34.0;
  const headLength = 58.0;
  ({double x, double y}) at(double along, double side) =>
      (x: a.x + ux * along - uy * side, y: a.y + uy * along + ux * side);
  const tail = _badgeRadius - 40;
  final tip = len - _badgeRadius - 10;
  final base = tip - headLength;
  return 'M${_fmt(at(tail, shaft))}'
      'L${_fmt(at(base, shaft))}'
      'L${_fmt(at(base, head))}'
      'L${_fmt(at(tip, 0))}'
      'L${_fmt(at(base, -head))}'
      'L${_fmt(at(base, -shaft))}'
      'L${_fmt(at(tail, -shaft))}Z';
}

String _diagramSvg(String arrowFill, List<String> arrows) {
  final out = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
    '<g fill="$arrowFill" stroke="$_inkHex" stroke-width="6" stroke-linejoin="round">',
  );
  for (final d in arrows) {
    out.write('<path d="$d"/>');
  }
  out.write('</g>');
  for (final e in _WuXing.values) {
    final c = _node(e);
    out.write(
      '<g transform="translate(${_fmt(c)})">'
      '<circle cx="5" cy="8" r="$_badgeRadius" fill="$_inkHex" fill-opacity="0.14"/>'
      '<circle r="$_badgeRadius" fill="${e.face}" stroke="$_inkHex" stroke-width="9"/>'
      '<g transform="translate(${-_glyphBox / 2} ${_iconCenter - _glyphBox / 2}) scale(${_glyphBox / 100})">'
      '${_glyph(e)}</g></g>',
    );
  }
  out.write('</svg>');
  return out.toString();
}

// ---- 图标：画在 100×100 的格子里，以 (50, 50) 为中心 ----

/// 每个图标绕中心的缩放，让它们看起来一样大；缩放后主线条 6、细节线 4。
const _fit = {
  _WuXing.wood: 0.94,
  _WuXing.fire: 0.88,
  _WuXing.earth: 1.04,
  _WuXing.metal: 0.85,
  _WuXing.water: 1.0,
};

String _glyph(_WuXing e) {
  final k = _fit[e]!;
  final line = 6 / k;
  final detail = 4 / k;
  final body = switch (e) {
    _WuXing.wood =>
      '<g fill="none" stroke="$_cream" stroke-linecap="round" stroke-linejoin="round">'
          '<path stroke-width="$line" d="M46 86C44.4 74 45.8 64 51 57"/>'
          '<path stroke-width="$line" d="M43 55.6C26.2 59.8 10.8 47.2 10.8 23.4C31.8 22 43 34.6 43 55.6Z"/>'
          '<path stroke-width="$detail" d="M37 48.5L21.5 33.5"/>'
          '</g>'
          '<path fill="$_cream" d="M50 58.4C48.6 36 64 17.8 89.2 15C90.6 40.2 75.2 58.4 50 58.4Z"/>'
          '<path fill="none" stroke="${e.face}" stroke-width="$detail" stroke-linecap="round" d="M56.5 51.5Q66.5 41.5 79.5 26.5"/>',
    _WuXing.fire =>
      '<path fill="$_cream" d="M47.7 92.1C27.4 92.1 16.4 78.1 17.9 60.9C19.5 46.9 28.9 40.6 30.5 28.2C36.7 36 38.3 42.2 36.7 48.4C41.4 34.4 50.8 23.5 52.3 7.9C64.8 20.4 71.1 31.3 67.9 45.3C71.1 40.6 74.2 37.5 75.7 32.8C82 45.3 80.4 57.8 77.3 65.6C74.2 81.2 61.7 92.1 47.7 92.1Z"/>'
          '<path fill="${e.face}" d="M47.7 85.1C35.2 85.1 29 75.7 30.5 65.6C32.1 56.2 38.3 51.6 41.4 40.6C46.1 48.4 50.8 53.1 52.3 60.1C55.5 56.2 57 53.1 57 47.7C64.8 57 66.4 67.2 63.3 75C60.1 82 55.5 85.1 47.7 85.1Z"/>'
          '<path fill="$_cream" d="M47.7 82C41.4 82 38.3 77.3 39.9 71.1C41.4 66.4 45.3 63.3 46.9 57C50 63.3 54.7 67.9 54.7 74.2C54.7 78.9 51.6 82 47.7 82Z"/>',
    _WuXing.earth =>
      '<path fill="$_cream" stroke="$_cream" stroke-width="$detail" stroke-linejoin="round" d="M8 80L29 48L37.5 57L52 18L63 35L71 27L92 80Z"/>'
          '<path fill="#E49B35" d="M52 23L46.5 37L50 33.5L53.5 38L57 32L60 35Z"/>',
    _WuXing.metal =>
      '<circle cx="50" cy="50" r="39" fill="$_inkHex"/>'
          '<circle cx="50" cy="50" r="30" fill="none" stroke="${e.face}" stroke-width="$detail"/>'
          '<rect x="38" y="38" width="24" height="24" rx="3" fill="${e.face}"/>',
    _WuXing.water =>
      '<path fill="$_cream" d="M5.8 58.5C20.1 52 30.5 41.6 38.3 32.5C47.4 22.1 61.7 16.9 74.7 22.1C86.4 27.3 89 40.3 81.2 45.5C76 49.4 69.5 45.5 70.8 40.3C63 39 55.2 44.2 53.9 52C52.6 55.9 55.2 58.5 59.1 58.5Z"/>'
          '<g fill="none" stroke="$_cream" stroke-width="$line" stroke-linecap="round">'
          '<path d="M7.1 68.9C14.9 63.7 22.7 63.7 30.5 68.9S46.1 74.1 53.9 68.9S69.5 63.7 77.3 68.9S87.7 72.8 91.6 70.2"/>'
          '<path d="M12.3 80.6C20.1 75.4 27.9 75.4 35.7 80.6S51.3 85.8 59.1 80.6S74.7 75.4 82.5 80.6"/>'
          '</g>',
  };
  return '<g transform="translate(50 50) scale($k) translate(-50 -50)">$body</g>';
}
