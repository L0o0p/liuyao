import 'package:flutter/material.dart';

/// 地支六合。六对地支两两相合。
class DiZhiLiuHeChart extends StatelessWidget {
  const DiZhiLiuHeChart({super.key});

  static const asset = 'assets/六合.jpg';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '地支六合。子丑合，寅亥合，卯戌合，辰酉合，巳申合，午未合。',
      child: Image.asset(
        asset,
        fit: BoxFit.fitWidth,
        excludeFromSemantics: true,
      ),
    );
  }
}
