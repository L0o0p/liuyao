/// 铜钱摇卦。背面为阳，字面为阴。三枚一起摇，共六次，从下往上装。
/// 老阳变阴，老阴变阳，少阳少阴不变。
const yaoGuaMnemonic =
    '背面为阳，字面为阴。\n'
    '三背老阳，两背一字少阴，\n'
    '一背两字少阳，三字老阴。\n'
    '摇六次，从下往上装。';

class YaoGuaOutcome {
  final String name;
  final int backs;
  final String role;
  final String mark;

  /// 装成卦之后这一爻怎么变。老阳变阴，老阴变阳，少阴少阳不变。
  final String change;

  const YaoGuaOutcome({
    required this.name,
    required this.backs,
    required this.role,
    required this.mark,
    required this.change,
  });

  int get chars => 3 - backs;

  /// 题干用的完整说法，例如「两个背面、一个字面」。
  String get face {
    if (backs == 3) return '三个背面';
    if (chars == 3) return '三个字面';
    final backText = backs == 2 ? '两个背面' : '一个背面';
    final charText = chars == 2 ? '两个字面' : '一个字面';
    return '$backText、$charText';
  }

  /// 对照表上的短说法，例如「两背一字」。
  String get shortFace {
    if (backs == 3) return '三个背面';
    if (chars == 3) return '三个字面';
    if (backs == 2) return '两背一字';
    return '一背两字';
  }

  String get balance {
    if (backs == 3) return '3阳面';
    if (chars == 3) return '3阴面';
    return '$backs阳 $chars阴';
  }
}

const List<YaoGuaOutcome> yaoGuaOutcomes = [
  YaoGuaOutcome(name: '老阳', backs: 3, role: '动爻', mark: '○', change: '老阳变阴'),
  YaoGuaOutcome(name: '少阴', backs: 2, role: '静爻', mark: '- -', change: '少阴不变'),
  YaoGuaOutcome(name: '少阳', backs: 1, role: '静爻', mark: '—', change: '少阳不变'),
  YaoGuaOutcome(name: '老阴', backs: 0, role: '动爻', mark: '✕', change: '老阴变阳'),
];

const List<String> yaoLineNames = ['初爻', '二爻', '三爻', '四爻', '五爻', '上爻'];

const List<String> yaoLineNotes = [
  '起卦根基',
  '臣位中位',
  '下卦之极',
  '上卦地爻',
  '尊位君位',
  '卦之终末',
];

const List<String> yaoGuaOrdinals = ['一', '二', '三', '四', '五', '六'];

YaoGuaOutcome? yaoGuaOutcomeOf(String name) {
  for (final outcome in yaoGuaOutcomes) {
    if (outcome.name == name) return outcome;
  }
  return null;
}

List<String> yaoGuaNames() => [
  for (final outcome in yaoGuaOutcomes) outcome.name,
];

String yaoGuaFact(String input) {
  final outcome = yaoGuaOutcomeOf(input);
  if (outcome != null) {
    return '${outcome.face}是${outcome.name}，${outcome.role}，记作${outcome.mark}，${outcome.change}';
  }
  final index = yaoLineNames.indexOf(input);
  if (index < 0) return input;
  return '第${yaoGuaOrdinals[index]}次摇出的爻装在$input，${yaoLineNotes[index]}';
}

List<String> yaoGuaSteps(String input) {
  final outcome = yaoGuaOutcomeOf(input);
  if (outcome != null) {
    return [
      '背面为阳，字面为阴',
      outcome.face,
      '${outcome.name}是${outcome.role}，记作${outcome.mark}，${outcome.change}',
      outcome.name,
    ];
  }
  final index = yaoLineNames.indexOf(input);
  if (index < 0) return const [];
  return [
    '三枚铜钱共摇六次',
    '从下往上装，第一次是初爻，第六次是上爻',
    '第${yaoGuaOrdinals[index]}次装在$input，${yaoLineNotes[index]}',
    input,
  ];
}
