import 'package:flutter/material.dart';

/// 十二支指诀。左手掌心图。
class DiZhiPalmChart extends StatelessWidget {
  const DiZhiPalmChart({super.key});

  static const asset = 'assets/指诀.png';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label:
          '十二支指诀。左手掌心：食指从根到尖是寅、卯、辰、巳，'
          '中指尖是午、根是丑，无名指尖是未、根是子，'
          '小指从尖到根是申、酉、戌，亥在小指根下。',
      child: Image.asset(
        asset,
        fit: BoxFit.fitWidth,
        excludeFromSemantics: true,
      ),
    );
  }
}
