import 'shi_ying.dart';

/// 卦所在的宫，写成「乾宫」。八宫顺序与 [palaceNames] 一致。
String palaceAnswer(String palace) => '$palace宫';

List<String> palaceAnswers() => [
  for (final palace in palaceNames) palaceAnswer(palace),
];

/// 先找到卦在哪一宫，再看它是本宫到归魂的第几卦。
List<String> guaGongSteps(String guaName) {
  final palace = palaceOf(guaName);
  final generation = generationOf(guaName);
  if (palace == null || generation == null) return const [];
  final mates = guasInPalace(palace);
  return [
    '${guaTitle(guaName)}在$palace宫',
    '$palace宫从本宫到归魂是${mates.join('、')}',
    '排第${generation + 1}，是${shiCiNames[generation]}',
    palaceAnswer(palace),
  ];
}
