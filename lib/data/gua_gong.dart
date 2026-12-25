import 'ba_gua.dart';
import 'shi_ying.dart';

/// 卦所在的宫，写成「乾宫」。八宫顺序与 [palaceNames] 一致。
String palaceAnswer(String palace) => '$palace宫';

List<String> palaceAnswers() => [
  for (final palace in palaceNames) palaceAnswer(palace),
];

/// 用寻世诀定世次，再用认宫诀推出卦宫：
/// 一二三六外卦宫，四五游魂内变更，归魂内卦是本宫。
List<String> guaGongSteps(String guaName) {
  final deduced = deduceHexagram(guaName);
  if (deduced == null) return const [];
  return [
    '${guaTitle(guaName)}：上${deduced.upper.name}（${deduced.upper.nature}）下${deduced.lower.name}（${deduced.lower.nature}）',
    deduced.shiRule,
    deduced.palaceRule,
    palaceAnswer(deduced.palace.name),
  ];
}
