import 'dart:math';

import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/rule_functions.dart';
import 'ba_gua.dart';
import 'di_zhi.dart';
import 'gua_data.dart';
import 'gua_gong.dart';
import 'kong_wang.dart';
import 'liu_qin.dart';
import 'shi_ying.dart';
import 'wang_xiang.dart';
import 'yao_gua.dart';
import 'yong_shen.dart';
import 'tian_gan.dart';
import 'wu_xing.dart';
import 'zhi_relations.dart';

/// 首轮怎么从模块的知识点里抽题。
enum FirstRoundKind {
  /// 每个知识点一题，顺序打乱。
  eachItem,

  /// 六十四卦：每个卦一题，卦名→卦象与卦象→卦名交错。
  guaAlternating,

  /// 综合练习：混合抽题，同一轮不重复知识点。
  mixed,
}

/// 一条知识点。键是 `questionType:input`，与 [Question.itemKey] 相同。
class KnowledgeItem {
  final String questionType;
  final String input;
  final String correctAnswer;
  final String text;

  /// 同类错误选项池，不含正确答案。出题时最多抽 3 个。
  final List<String> distractors;

  const KnowledgeItem({
    required this.questionType,
    required this.input,
    required this.correctAnswer,
    required this.text,
    required this.distractors,
  });

  String get itemKey => '$questionType:$input';
}

/// 学习模块。id 与已存进度一致，不能改名。
class StudyModule {
  final String id;
  final String name;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<String> questionTypes;
  final FirstRoundKind firstRound;
  final int? partSize;
  final List<String> sourceModuleIds;

  const StudyModule({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.questionTypes,
    required this.firstRound,
    this.partSize,
    this.sourceModuleIds = const [],
  });
}

/// 知识点目录。
///
/// 正确答案只由 questionType 和 input 决定。每次出题从干扰项池另抽至多 3 个
/// 错误选项，再打乱顺序。池子不足 3 个时（阴阳只有两个选项）不补假选项。
class KnowledgeCatalog {
  KnowledgeCatalog._();

  /// 十二长生的复习卡挂在规则上：阶段顺序 12 条，五行长生起点 5 条。
  /// 出题仍考推算，每次另抽一组依赖这条规则的日支和爻支。
  static const String changShengStageType = 'changsheng_stage';
  static const String changShengStartType = 'changsheng_start';

  /// 旧版本按「日支_爻支」记的十二长生卡，只在迁移和兼容旧记录时出现。
  static const String legacyChangShengType = 'changsheng';

  /// 算空亡的复习卡挂在六旬上。出题每次从这一旬里另抽一个日柱。
  static const String kongWangType = 'kongwang';

  /// 摇卦方法。四种铜钱结果各记一条。
  static const String yaoGuaType = 'yaogua';

  /// 八经卦与成卦。八个经卦各记一条，出题附三爻卦象。
  static const String baGuaType = 'bagua';

  /// 纳甲装地支。八个经卦各记一条，出题每次另抽一个内外爻位。
  static const String naJiaType = 'najia';

  /// 寻找卦宫的复习卡挂在八宫上。出题每次从这一宫里另抽一卦。
  static const String guaGongType = 'gong';

  /// 寻世应的复习卡挂在八个世次上。出题每次从该世次的八卦里另抽一卦。
  static const String shiYingType = 'shiying';

  /// 寻六亲的复习卡挂在五个六亲上。出题每次另抽一卦和爻支。
  static const String liuQinType = 'liuqin';

  /// 定用神按所测之事逐条记。
  static const String yongShenType = 'yongshen';

  /// 判断旺相的复习卡挂在旺相休囚死上。出题每次另抽月支和爻支。
  static const String wangXiangType = 'wangxiang';

  static const Map<String, String> questionTypeLabels = {
    'gan_wuxing': '天干五行',
    'zhi_wuxing': '地支五行',
    'gan_yinyang': '天干阴阳',
    'zhi_yinyang': '地支阴阳',
    'gan_direction': '天干方位',
    'zhi_direction': '地支方位',
    'gan_season': '天干季节',
    'zhi_season': '地支季节',
    'zhi_month': '地支月份',
    'zhi_hour': '地支时段',
    'zhi_liuhe': '六合',
    'zhi_sanhe': '三合',
    'zhi_sanxing': '三刑',
    'zhi_zixing': '自刑',
    'zhi_liuchong': '六冲',
    'zhi_liuhai': '六害',
    'zhi_poxiang': '相破',
    'finger_forward': '地支指诀',
    'finger_reverse': '指诀反查',
    'wuxing_sheng': '五行相生',
    'wuxing_ke': '五行相克',
    changShengStageType: '十二长生阶段',
    changShengStartType: '十二长生起点',
    kongWangType: '算空亡',
    yaoGuaType: '摇卦方法',
    baGuaType: '八经卦与成卦',
    'gua_to_xiang': '六十四卦',
    'xiang_to_gua': '六十四卦',
    naJiaType: '纳甲装地支',
    guaGongType: '寻找卦宫',
    shiYingType: '寻世应',
    liuQinType: '寻六亲',
    yongShenType: '定用神',
    wangXiangType: '判断旺相',
  };

  static final List<KnowledgeItem> items = _buildItems();

  static final Map<String, KnowledgeItem> _byKey = {
    for (final item in items) item.itemKey: item,
  };

  static final List<StudyModule> modules = _buildModules();

  static String questionTypeLabel(String questionType) {
    return questionTypeLabels[questionType] ?? questionType;
  }

  static KnowledgeItem? find(String questionType, String input) {
    return _byKey['$questionType:$input'];
  }

  static KnowledgeItem? byKey(String itemKey) => _byKey[itemKey];

  static StudyModule? module(String id) {
    for (final item in modules) {
      if (item.id == id) return item;
    }
    return null;
  }

  static List<StudyModule> modulesByIds(List<String> ids) {
    return [for (final id in ids) module(id)!];
  }

  static List<KnowledgeItem> itemsForTypes(List<String> types) {
    final wanted = types.toSet();
    return items.where((item) => wanted.contains(item.questionType)).toList();
  }

  /// 模块里的知识点，保持目录顺序。综合练习展开来源模块并去重。
  static List<KnowledgeItem> itemsForModule(String moduleId) {
    return _itemsForModule(moduleId, <String>{});
  }

  static List<KnowledgeItem> _itemsForModule(
    String moduleId,
    Set<String> visiting,
  ) {
    final found = module(moduleId);
    if (found == null || !visiting.add(moduleId)) return const [];
    if (found.sourceModuleIds.isNotEmpty) {
      final seen = <String>{};
      final result = <KnowledgeItem>[];
      for (final sourceId in found.sourceModuleIds) {
        for (final item in _itemsForModule(sourceId, visiting)) {
          if (seen.add(item.itemKey)) result.add(item);
        }
      }
      visiting.remove(moduleId);
      return result;
    }
    visiting.remove(moduleId);
    return itemsForTypes(found.questionTypes);
  }

  static String randomInput(String questionType, Random random) {
    final pool = itemsForTypes([questionType]);
    if (pool.isEmpty) {
      throw Exception('Unknown question type: $questionType');
    }
    return pool[random.nextInt(pool.length)].input;
  }

  static bool isChangShengRule(String questionType) =>
      questionType == changShengStageType ||
      questionType == changShengStartType;

  /// 给定题型和输入，itemKey 固定；错误选项和顺序随 [random] 变化。
  /// 普通知识点的正确答案也固定。十二长生规则卡多数时候出推算题，
  /// 日支、爻支随 [random] 抽取，正确答案是推出来的阶段；其余时候直接问规则。
  static Question generateQuestion(
    String questionType,
    String input, {
    Random? random,
  }) {
    final item = find(questionType, input);
    if (item == null) {
      throw Exception('Unknown question: $questionType:$input');
    }
    final rng = random ?? Random();
    if (questionType == baGuaType) {
      return baGuaQuestion(trigram: input, random: rng);
    }
    if (questionType == naJiaType) {
      return naJiaQuestion(trigram: input, random: rng);
    }
    if (questionType == kongWangType) {
      return kongWangQuestion(xun: input, random: rng);
    }
    if (questionType == guaGongType) {
      return guaGongQuestion(palace: input, random: rng);
    }
    if (questionType == shiYingType) {
      return shiYingQuestion(shiCi: input, random: rng);
    }
    if (questionType == liuQinType) {
      return liuQinQuestion(liuQin: input, random: rng);
    }
    if (questionType == wangXiangType) {
      return wangXiangQuestion(state: input, random: rng);
    }
    if (isChangShengRule(questionType) && rng.nextInt(4) != 0) {
      final String riZhi;
      final String yaoZhi;
      if (questionType == changShengStartType) {
        final candidates = diZhiCycle
            .where((zhi) => zhiWuXing[zhi] == input)
            .toList();
        riZhi = candidates[rng.nextInt(candidates.length)];
        yaoZhi = diZhiCycle[rng.nextInt(diZhiCycle.length)];
      } else {
        riZhi = diZhiCycle[rng.nextInt(diZhiCycle.length)];
        final start = wuXingChangShengStart[zhiWuXing[riZhi]]!;
        final offset =
            diZhiCycle.indexOf(start) + changShengCycle.indexOf(input);
        yaoZhi = diZhiCycle[offset % diZhiCycle.length];
      }
      return changShengQuestion(
        riZhi: riZhi,
        yaoZhi: yaoZhi,
        ruleType: questionType,
        random: rng,
      );
    }
    return Question(
      text: item.text,
      options: _options(item.correctAnswer, item.distractors, rng),
      correctAnswer: item.correctAnswer,
      questionType: item.questionType,
      input: item.input,
    );
  }

  /// 十二长生推算题。[ruleType] 决定记到哪张规则卡：
  /// 起点卡按日支五行，阶段卡按推出的阶段。
  static Question changShengQuestion({
    required String riZhi,
    required String yaoZhi,
    required String ruleType,
    Random? random,
  }) {
    final stage = getWuXingChangSheng(riZhi, yaoZhi);
    final element = zhiWuXing[riZhi];
    if (!isChangShengRule(ruleType) ||
        element == null ||
        !changShengCycle.contains(stage)) {
      throw ArgumentError('无法推算十二长生: $ruleType $riZhi $yaoZhi');
    }
    return Question(
      text: '日支$riZhi、爻支$yaoZhi，处于十二长生的哪个阶段？',
      options: _options(
        stage,
        _without(changShengCycle, stage),
        random ?? Random(),
      ),
      correctAnswer: stage,
      questionType: ruleType,
      input: ruleType == changShengStartType ? element : stage,
      context: {'riZhi': riZhi, 'yaoZhi': yaoZhi},
    );
  }

  /// 八经卦认卦题。题面附带三爻卦象图。
  static Question baGuaQuestion({required String trigram, Random? random}) {
    final item = find(baGuaType, trigram);
    final info = baGuaByName(trigram);
    if (item == null || info == null) {
      throw ArgumentError('无法生成八经卦题目: $trigram');
    }
    final rng = random ?? Random();
    return Question(
      text: item.text,
      options: _options(item.correctAnswer, item.distractors, rng),
      correctAnswer: item.correctAnswer,
      questionType: baGuaType,
      input: trigram,
      context: {'trigram': trigram},
    );
  }

  /// 纳甲装地支推算题。卡片记在经卦上，题面任抽一个内外爻位。
  static Question naJiaQuestion({
    required String trigram,
    int? yaoIndex,
    Random? random,
  }) {
    final item = find(naJiaType, trigram);
    final info = baGuaByName(trigram);
    if (item == null || info == null) {
      throw ArgumentError('无法生成纳甲题目: $trigram');
    }
    final rng = random ?? Random();
    final index = yaoIndex ?? rng.nextInt(6);
    if (index < 0 || index >= 6) {
      throw RangeError.range(index, 0, 5, 'yaoIndex');
    }
    final answer = info.zhiAt(index);
    final half = index < 3 ? '下卦' : '上卦';
    // 同阴阳属性的地支共 6 个，拿其余 5 个作干扰项，避免仅凭阴阳猜出答案。
    final samePolarity = [
      for (var i = info.isYang ? 0 : 1; i < diZhiCycle.length; i += 2)
        diZhiCycle[i],
    ];
    return Question(
      text: '$half为${info.fullLabel}，${yaoPositionNames[index]}装什么地支？',
      options: _options(answer, _without(samePolarity, answer), rng),
      correctAnswer: answer,
      questionType: naJiaType,
      input: trigram,
      context: {'trigram': trigram, 'yaoIndex': '$index'},
    );
  }

  /// 旬空推算题。卡片记在旬首上，题面是这一旬里的一个日柱。
  /// [riZhu] 写成「戊戌」；不传就从这一旬的十日里抽。
  static Question kongWangQuestion({
    required String xun,
    String? riZhu,
    Random? random,
  }) {
    final item = find(kongWangType, xun);
    final days = daysInXun(xun);
    if (item == null || days.isEmpty) {
      throw ArgumentError('无法推算空亡: $xun');
    }
    final rng = random ?? Random();
    final RiZhu day;
    if (riZhu == null) {
      day = days[rng.nextInt(days.length)];
    } else {
      final matched = days.where((candidate) => candidate.text == riZhu);
      if (matched.length != 1) {
        throw ArgumentError('$riZhu不在$xun旬');
      }
      day = matched.single;
    }
    final answer = kongWangOf(day.gan, day.zhi);
    if (answer == null || answer != item.correctAnswer) {
      throw StateError('空亡计算和目录不一致: $xun ${day.text}');
    }
    return Question(
      text: '${day.text}日，空亡的地支是？',
      options: _options(answer, item.distractors, rng),
      correctAnswer: answer,
      questionType: kongWangType,
      input: xun,
      context: {'riGan': day.gan, 'riZhi': day.zhi},
    );
  }

  /// 卦宫推算题。卡片记在宫上，题面是这一宫里的一卦。
  static Question guaGongQuestion({
    required String palace,
    String? guaName,
    Random? random,
  }) {
    final item = find(guaGongType, palace);
    final guas = guasInPalace(palace);
    if (item == null || guas.isEmpty) {
      throw ArgumentError('无法寻找卦宫: $palace');
    }
    final rng = random ?? Random();
    final String name;
    if (guaName == null) {
      name = guas[rng.nextInt(guas.length)];
    } else if (guas.contains(guaName)) {
      name = guaName;
    } else {
      throw ArgumentError('$guaName不在$palace宫');
    }
    final answer = palaceAnswer(palace);
    if (palaceOf(name) != palace || answer != item.correctAnswer) {
      throw StateError('卦宫计算和目录不一致: $palace $name');
    }
    return Question(
      text: '${guaTitle(name)}，属于哪一宫？',
      options: _options(answer, item.distractors, rng),
      correctAnswer: answer,
      questionType: guaGongType,
      input: palace,
      context: {'gua': name},
    );
  }

  /// 世应推算题。卡片记在世次上，题面是这个世次里的一卦。
  static Question shiYingQuestion({
    required String shiCi,
    String? guaName,
    Random? random,
  }) {
    final item = find(shiYingType, shiCi);
    final guas = guasInGeneration(shiCi);
    if (item == null || guas.isEmpty) {
      throw ArgumentError('无法推算世应: $shiCi');
    }
    final rng = random ?? Random();
    final String name;
    if (guaName == null) {
      name = guas[rng.nextInt(guas.length)];
    } else if (guas.contains(guaName)) {
      name = guaName;
    } else {
      throw ArgumentError('$guaName不是$shiCi卦');
    }
    final answer = shiYingOf(name);
    if (answer == null || answer != item.correctAnswer) {
      throw StateError('世应计算和目录不一致: $shiCi $name');
    }
    return Question(
      text: '${guaTitle(name)}，世爻和应爻在哪？',
      options: _options(answer, item.distractors, rng),
      correctAnswer: answer,
      questionType: shiYingType,
      input: shiCi,
      context: {'gua': name},
    );
  }

  /// 六亲推算题。卡片记在六亲上，题面是一卦加一个爻支。
  static Question liuQinQuestion({
    required String liuQin,
    String? guaName,
    String? yaoZhi,
    Random? random,
  }) {
    final item = find(liuQinType, liuQin);
    if (item == null || !liuQinNames.contains(liuQin)) {
      throw ArgumentError('无法推算六亲: $liuQin');
    }
    final rng = random ?? Random();
    final String name;
    final String zhi;
    if (guaName == null && yaoZhi == null) {
      final gong = wuXingSheng.keys.toList()[rng.nextInt(wuXingSheng.length)];
      final yaoElement = yaoWuXingForLiuQin(gong, liuQin);
      final zhis = zhiOfWuXing(yaoElement);
      final guas = guasForPalaceElement(gong);
      name = guas[rng.nextInt(guas.length)];
      zhi = zhis[rng.nextInt(zhis.length)];
    } else if (guaName != null && yaoZhi != null) {
      name = guaName;
      zhi = yaoZhi;
    } else {
      throw ArgumentError('卦名和爻支要一起给');
    }
    final answer = liuQinOfGua(name, zhi);
    if (answer == null || answer != item.correctAnswer) {
      throw StateError('六亲计算和目录不一致: $liuQin $name $zhi');
    }
    return Question(
      text: '${guaTitle(name)}，爻支$zhi，此爻是什么六亲？',
      options: _options(answer, item.distractors, rng),
      correctAnswer: answer,
      questionType: liuQinType,
      input: liuQin,
      context: {'gua': name, 'yaoZhi': zhi},
    );
  }

  /// 旺相推算题。卡片记在状态上，题面是月支加爻支。
  static Question wangXiangQuestion({
    required String state,
    String? monthZhi,
    String? yaoZhi,
    Random? random,
  }) {
    final item = find(wangXiangType, state);
    if (item == null || !wangXiangNames.contains(state)) {
      throw ArgumentError('无法判断旺相: $state');
    }
    final rng = random ?? Random();
    final String month;
    final String zhi;
    if (monthZhi == null && yaoZhi == null) {
      month = diZhiCycle[rng.nextInt(diZhiCycle.length)];
      final yaoElement = yaoWuXingForWangXiang(zhiWuXing[month]!, state);
      final zhis = zhiOfWuXing(yaoElement);
      zhi = zhis[rng.nextInt(zhis.length)];
    } else if (monthZhi != null && yaoZhi != null) {
      month = monthZhi;
      zhi = yaoZhi;
    } else {
      throw ArgumentError('月支和爻支要一起给');
    }
    final answer = wangXiangOf(month, zhi);
    if (answer == null || answer != item.correctAnswer) {
      throw StateError('旺相计算和目录不一致: $state $month $zhi');
    }
    return Question(
      text: '$month月，爻支$zhi，属于旺相休囚死的哪一种？',
      options: _options(answer, item.distractors, rng),
      correctAnswer: answer,
      questionType: wangXiangType,
      input: state,
      context: {'monthZhi': month, 'yaoZhi': zhi},
    );
  }

  /// 旧十二长生键的输入「日支_爻支」依赖的两张规则卡。认不出时返回 null。
  static ({String startKey, String stageKey})? legacyChangShengRules(
    String input,
  ) {
    final parts = input.split('_');
    if (parts.length != 2) return null;
    final element = zhiWuXing[parts[0]];
    final stage = getWuXingChangSheng(parts[0], parts[1]);
    if (element == null || !changShengCycle.contains(stage)) return null;
    return (
      startKey: '$changShengStartType:$element',
      stageKey: '$changShengStageType:$stage',
    );
  }

  static List<String> _options(
    String correct,
    List<String> distractors,
    Random rng,
  ) {
    final pool = List<String>.of(distractors)..shuffle(rng);
    final wrong = <String>[];
    final seen = <String>{correct};
    for (final candidate in pool) {
      if (!seen.add(candidate)) continue;
      wrong.add(candidate);
      if (wrong.length == 3) break;
    }
    return <String>[correct, ...wrong]..shuffle(rng);
  }

  static Question randomQuestionOfType(String questionType, Random random) {
    return generateQuestion(
      questionType,
      randomInput(questionType, random),
      random: random,
    );
  }

  /// 在模块登记的题型里等概率抽一种，再抽一条知识点。
  /// 综合练习先等概率选一个来源模块。
  static Question randomQuestionForModule(String moduleId, Random random) {
    final found = module(moduleId);
    if (found == null) {
      return randomQuestionOfType('gan_wuxing', random);
    }
    if (found.sourceModuleIds.isNotEmpty) {
      final source =
          found.sourceModuleIds[random.nextInt(found.sourceModuleIds.length)];
      return randomQuestionForModule(source, random);
    }
    if (found.questionTypes.isEmpty) {
      return randomQuestionOfType('gan_wuxing', random);
    }
    final type =
        found.questionTypes[random.nextInt(found.questionTypes.length)];
    return randomQuestionOfType(type, random);
  }
}

List<KnowledgeItem> _buildItems() {
  final built = <KnowledgeItem>[];
  final seen = <String>{};

  void add(KnowledgeItem item) {
    if (!seen.add(item.itemKey)) {
      throw StateError('重复知识点: ${item.itemKey}');
    }
    if (item.correctAnswer.isEmpty || item.correctAnswer == '未知') {
      throw StateError('知识点缺少正确答案: ${item.itemKey}');
    }
    if (item.distractors.isEmpty ||
        item.distractors.contains(item.correctAnswer)) {
      throw StateError('干扰项池不合法: ${item.itemKey}');
    }
    built.add(item);
  }

  final ganNames = tianGan.map((item) => item['name']!).toList();
  final zhiNames = diZhi.map((item) => item['name']!).toList();
  final wuXingNames = wuXingSheng.keys.toList();
  const yinYang = ['阳', '阴'];
  final directions = [
    ..._fieldValues(tianGan, 'direction'),
    ..._fieldValues(diZhi, 'direction'),
  ];
  final seasons = [
    ..._fieldValues(tianGan, 'season'),
    ..._fieldValues(diZhi, 'season'),
  ];
  final months = [
    ..._fieldValues(tianGan, 'month'),
    ..._fieldValues(diZhi, 'month'),
  ];
  final hours = _fieldValues(diZhi, 'hour');
  final joints = _fieldValues(diZhi, 'fingerJoint');

  void addNamed({
    required String type,
    required List<String> names,
    required String Function(String name) answerOf,
    required String Function(String name) textOf,
    required List<String> pool,
  }) {
    for (final name in names) {
      final correct = answerOf(name);
      add(
        KnowledgeItem(
          questionType: type,
          input: name,
          correctAnswer: correct,
          text: textOf(name),
          distractors: _without(pool, correct),
        ),
      );
    }
  }

  addNamed(
    type: 'gan_wuxing',
    names: ganNames,
    answerOf: getGanWuXing,
    textOf: (name) => '$name 属于什么五行？',
    pool: wuXingNames,
  );
  addNamed(
    type: 'zhi_wuxing',
    names: zhiNames,
    answerOf: getZhiWuXing,
    textOf: (name) => '$name 属于什么五行？',
    pool: wuXingNames,
  );
  addNamed(
    type: 'gan_yinyang',
    names: ganNames,
    answerOf: getGanYinYang,
    textOf: (name) => '$name 属于阴还是阳？',
    pool: yinYang,
  );
  addNamed(
    type: 'zhi_yinyang',
    names: zhiNames,
    answerOf: getZhiYinYang,
    textOf: (name) => '$name 属于阴还是阳？',
    pool: yinYang,
  );
  addNamed(
    type: 'gan_direction',
    names: ganNames,
    answerOf: getGanDirection,
    textOf: (name) => '$name 对应的方位是？',
    pool: directions,
  );
  addNamed(
    type: 'zhi_direction',
    names: zhiNames,
    answerOf: getZhiDirection,
    textOf: (name) => '$name 对应的方位是？',
    pool: directions,
  );
  addNamed(
    type: 'gan_season',
    names: ganNames,
    answerOf: getGanSeason,
    textOf: (name) => '$name 对应的季节是？',
    pool: seasons,
  );
  addNamed(
    type: 'zhi_season',
    names: zhiNames,
    answerOf: getZhiSeason,
    textOf: (name) => '$name 对应的季节是？',
    pool: seasons,
  );
  addNamed(
    type: 'zhi_month',
    names: zhiNames,
    answerOf: getZhiMonth,
    textOf: (name) => '$name 对应的月份是？',
    pool: months,
  );
  addNamed(
    type: 'zhi_hour',
    names: zhiNames,
    answerOf: getZhiHour,
    textOf: (name) => '$name 对应的时间段是？',
    pool: hours,
  );

  for (final zhi in zhiNames) {
    final correct = getLiuHe(zhi);
    add(
      KnowledgeItem(
        questionType: 'zhi_liuhe',
        input: zhi,
        correctAnswer: correct,
        text: '谁和$zhi 六合？',
        distractors: _without(zhiNames, correct),
      ),
    );
  }

  final sanHePool = _fakeTriples({
    for (final group in sanHe) _canonical(group),
  });
  for (final group in sanHe) {
    add(
      KnowledgeItem(
        questionType: 'zhi_sanhe',
        input: group.join(),
        correctAnswer: group.join(' '),
        text: '以下哪个是三合组合？',
        distractors: sanHePool,
      ),
    );
  }

  for (final zhi in diZhiCycle) {
    final chong = liuChongOf(zhi);
    add(
      KnowledgeItem(
        questionType: 'zhi_liuchong',
        input: zhi,
        correctAnswer: chong,
        text: '谁和$zhi 六冲？',
        distractors: _without(zhiNames, chong),
      ),
    );
  }

  for (final row in diZhi) {
    final name = row['name']!;
    final joint = row['fingerJoint']!;
    add(
      KnowledgeItem(
        questionType: 'finger_forward',
        input: name,
        correctAnswer: joint,
        text: '$name 对应的指节是？',
        distractors: _without(joints, joint),
      ),
    );
    add(
      KnowledgeItem(
        questionType: 'finger_reverse',
        input: joint,
        correctAnswer: name,
        text: '$joint 对应的地支是？',
        distractors: _without(zhiNames, name),
      ),
    );
  }

  for (final name in wuXingNames) {
    final sheng = getWuXingSheng(name);
    add(
      KnowledgeItem(
        questionType: 'wuxing_sheng',
        input: name,
        correctAnswer: sheng,
        text: '五行 $name 所生的是什么五行？',
        distractors: _without(wuXingNames, sheng),
      ),
    );
    final ke = getWuXingKe(name);
    add(
      KnowledgeItem(
        questionType: 'wuxing_ke',
        input: name,
        correctAnswer: ke,
        text: '五行 $name 所克的是什么五行？',
        distractors: _without(wuXingNames, ke),
      ),
    );
  }

  // 这里的题干和答案是直接问规则的那种题，推算题在出题时另行生成。
  for (var i = 0; i < changShengCycle.length; i++) {
    final stage = changShengCycle[i];
    final previous =
        changShengCycle[(i - 1 + changShengCycle.length) %
            changShengCycle.length];
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.changShengStageType,
        input: stage,
        correctAnswer: stage,
        text: '十二长生里，「$previous」之后是哪个阶段？',
        distractors: _without(changShengCycle, stage),
      ),
    );
  }
  for (final entry in wuXingChangShengStart.entries) {
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.changShengStartType,
        input: entry.key,
        correctAnswer: entry.value,
        text: '${entry.key}的长生在哪个地支？',
        distractors: _without(diZhiCycle, entry.value),
      ),
    );
  }

  for (final outcome in yaoGuaOutcomes) {
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.yaoGuaType,
        input: outcome.name,
        correctAnswer: outcome.name,
        text: '${outcome.face}，这一爻是什么？',
        distractors: _without(yaoGuaNames(), outcome.name),
      ),
    );
  }

  final trigramLabels = baGuaLabels();
  for (final info in baGuaList) {
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.baGuaType,
        input: info.name,
        correctAnswer: info.fullLabel,
        text: '这个三爻卦象是哪一卦？',
        distractors: _without(trigramLabels, info.fullLabel),
      ),
    );
  }

  for (final info in baGuaList) {
    final answer = info.innerZhi.first;
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.naJiaType,
        input: info.name,
        correctAnswer: answer,
        text: '下卦为${info.fullLabel}，初爻装什么地支？',
        distractors: _without(diZhiCycle, answer),
      ),
    );
  }

  final kongPairs = kongWangPairs();
  for (var i = 0; i < xunHeadBranches.length; i++) {
    final xun = '甲${xunHeadBranches[i]}';
    final answer = kongPairs[i];
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.kongWangType,
        input: xun,
        correctAnswer: answer,
        text: '$xun旬，空亡的地支是？',
        distractors: _without(kongPairs, answer),
      ),
    );
  }

  final guaNames = getAllGuaNames();
  final guaXiangs = getAllGuaXiang();
  for (final name in guaNames) {
    final xiang = getGuaXiang(name)!;
    add(
      KnowledgeItem(
        questionType: 'gua_to_xiang',
        input: name,
        correctAnswer: xiang,
        text: '卦「$name」的卦象是哪个？',
        distractors: _without(guaXiangs, xiang),
      ),
    );
    add(
      KnowledgeItem(
        questionType: 'xiang_to_gua',
        input: xiang,
        correctAnswer: name,
        text: '卦象「$xiang」对应的卦名是哪个？',
        distractors: _without(guaNames, name),
      ),
    );
  }

  for (final palace in palaceNames) {
    final answer = palaceAnswer(palace);
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.guaGongType,
        input: palace,
        correctAnswer: answer,
        text: '这一宫叫什么？',
        distractors: _without(palaceAnswers(), answer),
      ),
    );
  }

  final shiPairs = shiYingPairs();
  for (final ci in shiCiNames) {
    final answer = shiYingAnswerFor(shiCiNames.indexOf(ci));
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.shiYingType,
        input: ci,
        correctAnswer: answer,
        text: '$ci卦，世爻和应爻在哪？',
        distractors: _without(shiPairs, answer),
      ),
    );
  }

  for (final liuQin in liuQinNames) {
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.liuQinType,
        input: liuQin,
        correctAnswer: liuQin,
        text: '哪一种关系取$liuQin？',
        distractors: _without(liuQinNames, liuQin),
      ),
    );
  }
  for (final matter in yongShenMatters) {
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.yongShenType,
        input: matter.matter,
        correctAnswer: matter.yongShen,
        text: '测${matter.matter}，用神取什么？',
        distractors: _without(yongShenAnswers, matter.yongShen),
      ),
    );
  }
  for (final state in wangXiangNames) {
    add(
      KnowledgeItem(
        questionType: KnowledgeCatalog.wangXiangType,
        input: state,
        correctAnswer: state,
        text: '月令的哪一种关系是$state？',
        distractors: _without(wangXiangNames, state),
      ),
    );
  }

  return built;
}

List<StudyModule> _buildModules() {
  const modules = <StudyModule>[
    StudyModule(
      id: 'tiangandizhi_wuxing',
      name: '天干地支五行',
      subtitle: '学习天干地支的五行属性',
      icon: Icons.eco,
      color: Colors.green,
      questionTypes: ['gan_wuxing', 'zhi_wuxing'],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'tiangandizhi_yinyang',
      name: '天干地支阴阳',
      subtitle: '掌握天干地支的阴阳属性',
      icon: Icons.brightness_6,
      color: Colors.orange,
      questionTypes: ['gan_yinyang', 'zhi_yinyang'],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'tiangandizhi_direction',
      name: '方位对应',
      subtitle: '方位、季节与月份',
      icon: Icons.explore,
      color: Colors.blue,
      questionTypes: [
        'gan_direction',
        'zhi_direction',
        'gan_season',
        'zhi_season',
        'zhi_month',
      ],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'tiangandizhi_time',
      name: '时间对应',
      subtitle: '十二支对应的时段',
      icon: Icons.schedule,
      color: Colors.purple,
      questionTypes: ['zhi_hour'],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'tiangandizhi_shengke',
      name: '五行生克',
      subtitle: '学习五行之间的生克关系',
      icon: Icons.sync_alt,
      color: Colors.lightGreen,
      questionTypes: ['wuxing_sheng', 'wuxing_ke'],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'tiangandizhi_comprehensive',
      name: '天干地支综合练习',
      subtitle: '综合练习天干地支五行、阴阳、方位、时间、生克关系',
      icon: Icons.quiz,
      color: Colors.cyan,
      questionTypes: [
        'gan_wuxing',
        'zhi_wuxing',
        'gan_yinyang',
        'zhi_yinyang',
        'gan_direction',
        'zhi_direction',
        'gan_season',
        'zhi_season',
        'zhi_month',
        'zhi_hour',
        'wuxing_sheng',
        'wuxing_ke',
      ],
      firstRound: FirstRoundKind.mixed,
    ),
    StudyModule(
      id: 'wuxing',
      name: '十二支指诀',
      subtitle: '地支对应手指关节的快速记忆法',
      icon: Icons.psychology,
      color: Colors.teal,
      questionTypes: ['finger_forward', 'finger_reverse'],
      firstRound: FirstRoundKind.eachItem,
    ),
    // 六冲可以按键出题，但不进首轮，避免改掉现有覆盖维度。
    StudyModule(
      id: 'hechong',
      name: '六合三合六冲',
      subtitle: '判断人事关系、事情走向的规则',
      icon: Icons.compare_arrows,
      color: Colors.indigo,
      questionTypes: ['zhi_liuhe', 'zhi_sanhe'],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'shierchangsheng',
      name: '十二长生',
      subtitle: '用来判断某个爻（事物）的旺衰强弱',
      icon: Icons.timeline,
      color: Colors.deepOrange,
      questionTypes: [
        KnowledgeCatalog.changShengStageType,
        KnowledgeCatalog.changShengStartType,
      ],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'yaogua',
      name: '摇卦方法',
      subtitle: '铜钱的四种结果与从下往上装爻',
      icon: Icons.toll,
      color: Colors.orange,
      questionTypes: [KnowledgeCatalog.yaoGuaType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'bagua',
      name: '八经卦与成卦',
      subtitle: '认出三爻经卦，由上下卦合出六十四卦',
      icon: Icons.view_agenda,
      color: Colors.teal,
      questionTypes: [KnowledgeCatalog.baGuaType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'kongwang',
      name: '算空亡',
      subtitle: '由日柱算出旬空的两个地支',
      icon: Icons.hourglass_empty,
      color: Colors.deepPurple,
      questionTypes: [KnowledgeCatalog.kongWangType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: '64gua',
      name: '六十四卦',
      subtitle: '速记六十四卦卦象',
      icon: Icons.grain,
      color: Colors.brown,
      questionTypes: ['gua_to_xiang', 'xiang_to_gua'],
      firstRound: FirstRoundKind.guaAlternating,
      partSize: 16,
    ),
    StudyModule(
      id: 'najia',
      name: '纳甲装地支',
      subtitle: '按阳顺阴逆给内外卦六个爻配上地支',
      icon: Icons.format_list_numbered,
      color: Colors.indigo,
      questionTypes: [KnowledgeCatalog.naJiaType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'guagong',
      name: '寻找卦宫',
      subtitle: '由卦名找出它属于乾坤震巽坎离艮兑哪一宫',
      icon: Icons.account_tree,
      color: Colors.cyan,
      questionTypes: [KnowledgeCatalog.guaGongType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'shiying',
      name: '寻世应',
      subtitle: '由卦在本宫中的位置找出世爻和应爻',
      icon: Icons.swap_vert,
      color: Colors.red,
      questionTypes: [KnowledgeCatalog.shiYingType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'liuqin',
      name: '寻六亲',
      subtitle: '由卦宫五行和爻支五行判断六亲',
      icon: Icons.family_restroom,
      color: Colors.pink,
      questionTypes: [KnowledgeCatalog.liuQinType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'yongshen',
      name: '定用神',
      subtitle: '按所测之事选取用神',
      icon: Icons.center_focus_strong,
      color: Colors.amber,
      questionTypes: [KnowledgeCatalog.yongShenType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'wangxiang',
      name: '判断旺相',
      subtitle: '由月令判断爻的旺相休囚死',
      icon: Icons.wb_sunny,
      color: Colors.lightBlue,
      questionTypes: [KnowledgeCatalog.wangXiangType],
      firstRound: FirstRoundKind.eachItem,
    ),
    StudyModule(
      id: 'comprehensive',
      name: '综合练习',
      subtitle: '混合各种题型，全面复习',
      icon: Icons.quiz,
      color: Colors.blueGrey,
      questionTypes: [],
      firstRound: FirstRoundKind.mixed,
      sourceModuleIds: [
        'tiangandizhi_comprehensive',
        'wuxing',
        'hechong',
        'shierchangsheng',
        'yaogua',
        'bagua',
        'kongwang',
        '64gua',
        'najia',
        'guagong',
        'shiying',
        'liuqin',
        'yongshen',
        'wangxiang',
      ],
    ),
  ];

  final ids = <String>{};
  for (final module in modules) {
    if (!ids.add(module.id)) {
      throw StateError('重复模块: ${module.id}');
    }
    for (final type in module.questionTypes) {
      if (!KnowledgeCatalog.items.any((item) => item.questionType == type)) {
        throw StateError('${module.id} 引用了没有知识点的题型 $type');
      }
    }
    for (final source in module.sourceModuleIds) {
      if (!modules.any((item) => item.id == source)) {
        throw StateError('${module.id} 引用了不存在的来源模块 $source');
      }
    }
  }
  return modules;
}

List<String> _fieldValues(List<Map<String, String>> rows, String field) {
  final seen = <String>{};
  final result = <String>[];
  for (final row in rows) {
    final value = row[field];
    if (value == null || value.isEmpty || !seen.add(value)) continue;
    result.add(value);
  }
  return result;
}

List<String> _without(Iterable<String> pool, String correct) {
  final seen = <String>{};
  final result = <String>[];
  for (final value in pool) {
    if (value.isEmpty || value == correct || !seen.add(value)) continue;
    result.add(value);
  }
  return result;
}

String _canonical(List<String> group) {
  final copy = List<String>.from(group)
    ..sort((a, b) => diZhiCycle.indexOf(a).compareTo(diZhiCycle.indexOf(b)));
  return copy.join();
}

/// 三个地支的组合，排除真正的三合/三刑，避免干扰项里出现另一个正确答案。
List<String> _fakeTriples(Set<String> excludedCanonical) {
  final names = diZhiCycle;
  final pool = <String>[];
  for (var i = 0; i < names.length; i++) {
    for (var j = i + 1; j < names.length; j++) {
      for (var k = j + 1; k < names.length; k++) {
        final group = [names[i], names[j], names[k]];
        if (excludedCanonical.contains(group.join())) continue;
        pool.add(group.join(' '));
      }
    }
  }
  return pool;
}
