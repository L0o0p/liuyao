import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/ba_gua.dart';
import 'wu_xing_diagram.dart';

/// 八经卦选项左侧的小圆章。乾坤震巽艮兑用 [assets/images/bagua] 素材；
/// 离、坎复用五行火、水图标，圆章外形与八卦素材同一套描边。
class BaGuaIcon extends StatelessWidget {
  final BaGuaInfo info;
  final double size;

  const BaGuaIcon({super.key, required this.info, this.size = 28});

  /// 选项是「乾（天）」这类八经卦称呼时返回图标，否则返回 null。
  static BaGuaIcon? forOption(String option, {double size = 28}) {
    for (final info in baGuaList) {
      if (option == info.fullLabel) {
        return BaGuaIcon(info: info, size: size);
      }
    }
    return null;
  }

  static const _assets = {
    '乾': 'assets/images/bagua/qian_sky.svg',
    '坤': 'assets/images/bagua/kun_earth.svg',
    '震': 'assets/images/bagua/zhen_thunder.svg',
    '巽': 'assets/images/bagua/xun_wind.svg',
    '艮': 'assets/images/bagua/gen_mountain.svg',
    '兑': 'assets/images/bagua/dui_lake.svg',
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: info.fullLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: switch (info.name) {
          '离' => const _WuXingBadge(element: WuXingElement.fire),
          '坎' => const _WuXingBadge(element: WuXingElement.water),
          _ => SvgPicture.asset(_assets[info.name]!, fit: BoxFit.contain),
        },
      ),
    );
  }
}

/// 离、坎圆章：外形对齐八卦 SVG（底影 + 描边圆），中间放五行火/水图标。
class _WuXingBadge extends StatelessWidget {
  final WuXingElement element;

  const _WuXingBadge({required this.element});

  static const _ink = Color(0xFF5B3A1F);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        final diameter = size * 0.82;
        final stroke = size * 0.05;
        return Stack(
          children: [
            Positioned(
              left: size * 0.09,
              top: size * 0.12,
              child: Container(
                width: diameter,
                height: diameter,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _ink,
                ),
              ),
            ),
            Positioned(
              left: size * 0.09,
              top: size * 0.07,
              child: Container(
                width: diameter,
                height: diameter,
                padding: EdgeInsets.all(size * 0.16),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: WuXingGlyph.faceOf(element),
                  border: Border.all(color: _ink, width: stroke),
                ),
                child: WuXingGlyph(element),
              ),
            ),
          ],
        );
      },
    );
  }
}
