import 'gua_data.dart';
import 'shi_ying.dart';

/// 八经卦（三爻经卦）与京房纳甲装地支数据。
///
/// [lines] 按自下而上顺序存放三爻：`[初/四爻(地), 二/五爻(人), 三/上爻(天)]`，
/// `true` 为阳爻（—），`false` 为阴爻（- -）。
class BaGuaInfo {
  final String name;
  final String nature;
  final String symbol;
  final String mnemonic;
  final String wuXing;
  final bool isYang;
  final List<bool> lines;
  final List<String> innerZhi;
  final List<String> outerZhi;

  const BaGuaInfo({
    required this.name,
    required this.nature,
    required this.symbol,
    required this.mnemonic,
    required this.wuXing,
    required this.isYang,
    required this.lines,
    required this.innerZhi,
    required this.outerZhi,
  });

  /// 选项和提示用的完整称呼，如「乾（天）」。
  String get fullLabel => '$name（$nature）';

  /// 某爻位（0=初爻 .. 5=上爻）装的地支。
  String zhiAt(int yaoIndex) {
    if (yaoIndex < 0 || yaoIndex >= 6) {
      throw RangeError.range(yaoIndex, 0, 5, 'yaoIndex');
    }
    return yaoIndex < 3 ? innerZhi[yaoIndex] : outerZhi[yaoIndex - 3];
  }
}

const baGuaMnemonic =
    '乾三连，坤六断，震仰盂，艮覆碗，\n'
    '离中虚，坎中满，兑上缺，巽下断。\n'
    '六爻拆成下卦（1–3爻）与上卦（4–6爻），先念上卦再念下卦。';

const naJiaMnemonic =
    '阳卦隔位顺排，阴卦隔位逆排：\n'
    '乾震子午，坎寅申，艮辰戌；\n'
    '坤未丑，巽丑未，离卯酉，兑巳亥。';

const xunShiMnemonic =
    '天同二世天变五，地同四世地变初，\n'
    '本宫六世三世异，人同游魂人变归。\n'
    '应爻与世爻隔两位。';

const renGongMnemonic =
    '先按寻世诀定世次，再按认宫诀找卦宫：\n'
    '一二三六外卦宫，四五游魂内变更，归魂内卦是本宫。';

const List<BaGuaInfo> baGuaList = [
  BaGuaInfo(
    name: '乾',
    nature: '天',
    symbol: '☰',
    mnemonic: '乾三连',
    wuXing: '金',
    isYang: true,
    lines: [true, true, true],
    innerZhi: ['子', '寅', '辰'],
    outerZhi: ['午', '申', '戌'],
  ),
  BaGuaInfo(
    name: '坤',
    nature: '地',
    symbol: '☷',
    mnemonic: '坤六断',
    wuXing: '土',
    isYang: false,
    lines: [false, false, false],
    innerZhi: ['未', '巳', '卯'],
    outerZhi: ['丑', '亥', '酉'],
  ),
  BaGuaInfo(
    name: '震',
    nature: '雷',
    symbol: '☳',
    mnemonic: '震仰盂',
    wuXing: '木',
    isYang: true,
    lines: [true, false, false],
    innerZhi: ['子', '寅', '辰'],
    outerZhi: ['午', '申', '戌'],
  ),
  BaGuaInfo(
    name: '巽',
    nature: '风',
    symbol: '☴',
    mnemonic: '巽下断',
    wuXing: '木',
    isYang: false,
    lines: [false, true, true],
    innerZhi: ['丑', '亥', '酉'],
    outerZhi: ['未', '巳', '卯'],
  ),
  BaGuaInfo(
    name: '坎',
    nature: '水',
    symbol: '☵',
    mnemonic: '坎中满',
    wuXing: '水',
    isYang: true,
    lines: [false, true, false],
    innerZhi: ['寅', '辰', '午'],
    outerZhi: ['申', '戌', '子'],
  ),
  BaGuaInfo(
    name: '离',
    nature: '火',
    symbol: '☲',
    mnemonic: '离中虚',
    wuXing: '火',
    isYang: false,
    lines: [true, false, true],
    innerZhi: ['卯', '丑', '亥'],
    outerZhi: ['酉', '未', '巳'],
  ),
  BaGuaInfo(
    name: '艮',
    nature: '山',
    symbol: '☶',
    mnemonic: '艮覆碗',
    wuXing: '土',
    isYang: true,
    lines: [false, false, true],
    innerZhi: ['辰', '午', '申'],
    outerZhi: ['戌', '子', '寅'],
  ),
  BaGuaInfo(
    name: '兑',
    nature: '泽',
    symbol: '☱',
    mnemonic: '兑上缺',
    wuXing: '金',
    isYang: false,
    lines: [true, true, false],
    innerZhi: ['巳', '卯', '丑'],
    outerZhi: ['亥', '酉', '未'],
  ),
];

final Map<String, BaGuaInfo> _byName = {
  for (final info in baGuaList) info.name: info,
};

final Map<String, BaGuaInfo> _byNature = {
  for (final info in baGuaList) info.nature: info,
};

BaGuaInfo? baGuaByName(String name) => _byName[name];

BaGuaInfo? baGuaByNature(String nature) => _byNature[nature];

/// 按三爻（自下而上 `[地, 人, 天]`）反查经卦。
BaGuaInfo? baGuaByLines(List<bool> lines) {
  if (lines.length != 3) return null;
  for (final info in baGuaList) {
    if (info.lines[0] == lines[0] &&
        info.lines[1] == lines[1] &&
        info.lines[2] == lines[2]) {
      return info;
    }
  }
  return null;
}

/// 取反后的经卦（三爻阴阳全变，用于认宫诀「四五游魂内变更」）。
BaGuaInfo invertBaGua(BaGuaInfo info) {
  final inverted = [for (final line in info.lines) !line];
  return baGuaByLines(inverted)!;
}

/// 拆出六十四卦的上卦（外卦）与下卦（内卦）。
({BaGuaInfo upper, BaGuaInfo lower})? splitHexagram(String guaName) {
  final xiang = getGuaXiang(guaName);
  if (xiang == null || xiang.length != 2) return null;
  final upper = baGuaByNature(xiang[0]);
  final lower = baGuaByNature(xiang[1]);
  if (upper == null || lower == null) return null;
  return (upper: upper, lower: lower);
}

/// 某六十四卦的自下而上六根爻（初爻到上爻）。
List<bool>? hexagramLines(String guaName) {
  final pair = splitHexagram(guaName);
  if (pair == null) return null;
  return [...pair.lower.lines, ...pair.upper.lines];
}

/// 用寻世诀 + 认宫诀实时推算六十四卦的世次与卦宫。
class HexagramDeduction {
  final String guaName;
  final BaGuaInfo upper;
  final BaGuaInfo lower;
  final bool sameDi;
  final bool sameRen;
  final bool sameTian;

  /// 世次下标 0..7（本宫、一世、二世、三世、四世、五世、游魂、归魂）。
  final int generation;

  /// 寻世诀对应的一句口诀说明。
  final String shiRule;

  /// 认宫诀推出来的卦宫经卦。
  final BaGuaInfo palace;

  /// 认宫诀对应的一句口诀说明。
  final String palaceRule;

  const HexagramDeduction({
    required this.guaName,
    required this.upper,
    required this.lower,
    required this.sameDi,
    required this.sameRen,
    required this.sameTian,
    required this.generation,
    required this.shiRule,
    required this.palace,
    required this.palaceRule,
  });

  String get shiCi => shiCiNames[generation];

  int get shiIndex => shiYaoIndex[generation];

  int get yingIndex => (shiIndex + 3) % yaoPositionNames.length;
}

HexagramDeduction? deduceHexagram(String guaName) {
  final pair = splitHexagram(guaName);
  if (pair == null) return null;
  final upper = pair.upper;
  final lower = pair.lower;

  final sameDi = lower.lines[0] == upper.lines[0];
  final sameRen = lower.lines[1] == upper.lines[1];
  final sameTian = lower.lines[2] == upper.lines[2];

  final int generation;
  final String shiRule;
  if (sameDi && sameRen && sameTian) {
    generation = 0;
    shiRule = '天地人三爻全同 → 本宫六世';
  } else if (!sameDi && !sameRen && !sameTian) {
    generation = 3;
    shiRule = '天地人三爻全异 → 三世异';
  } else if (sameTian && !sameRen && !sameDi) {
    generation = 2;
    shiRule = '仅天爻（三/上）相同 → 天同二世';
  } else if (!sameTian && sameRen && sameDi) {
    generation = 5;
    shiRule = '仅天爻（三/上）不同 → 天变五世';
  } else if (!sameTian && !sameRen && sameDi) {
    generation = 4;
    shiRule = '仅地爻（初/四）相同 → 地同四世';
  } else if (sameTian && sameRen && !sameDi) {
    generation = 1;
    shiRule = '仅地爻（初/四）不同 → 地变一世';
  } else if (!sameTian && sameRen && !sameDi) {
    generation = 6;
    shiRule = '仅人爻（二/五）相同 → 人同游魂';
  } else {
    generation = 7;
    shiRule = '仅人爻（二/五）不同 → 人变归魂';
  }

  final BaGuaInfo palace;
  final String palaceRule;
  if (generation <= 3) {
    palace = upper;
    palaceRule = '一二三六外卦宫 → 取上卦${upper.name}，属${palace.name}宫';
  } else if (generation <= 6) {
    palace = invertBaGua(lower);
    palaceRule =
        '四五游魂内变更 → 下卦${lower.name}三爻全反得${palace.name}，属${palace.name}宫';
  } else {
    palace = lower;
    palaceRule = '归魂内卦是本宫 → 取下卦${lower.name}，属${palace.name}宫';
  }

  return HexagramDeduction(
    guaName: guaName,
    upper: upper,
    lower: lower,
    sameDi: sameDi,
    sameRen: sameRen,
    sameTian: sameTian,
    generation: generation,
    shiRule: shiRule,
    palace: palace,
    palaceRule: palaceRule,
  );
}

List<String> baGuaLabels() => [for (final info in baGuaList) info.fullLabel];

/// 纳甲装地支的分步解析。
List<String> naJiaSteps(String trigramName, int yaoIndex) {
  final info = baGuaByName(trigramName);
  if (info == null || yaoIndex < 0 || yaoIndex >= 6) return const [];
  final isInner = yaoIndex < 3;
  final halfLabel = isInner ? '下卦（内卦）' : '上卦（外卦）';
  final sequence = isInner ? info.innerZhi : info.outerZhi;
  final positions = isInner ? const ['初', '二', '三'] : const ['四', '五', '上'];
  final joined = [
    for (var i = 0; i < 3; i++) '${positions[i]}${sequence[i]}',
  ].join('、');
  final answer = info.zhiAt(yaoIndex);
  return [
    '${info.name}（${info.nature}）属${info.isYang ? '阳卦，隔位顺排' : '阴卦，隔位逆排'}',
    '${info.name}在$halfLabel从${sequence.first}起：$joined',
    '${yaoPositionNames[yaoIndex]}装$answer',
    answer,
  ];
}
