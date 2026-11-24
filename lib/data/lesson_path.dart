import 'atlas_tables.dart';
import 'chapters.dart';
import 'di_zhi.dart';
import 'gua_data.dart';
import 'knowledge_catalog.dart';
import 'study_groups.dart';
import 'yao_gua.dart';
import 'zhi_relations.dart';

enum LessonKind { lesson, test }

/// 地图上的一个节点。普通课登记本课知识点，测验混合考整个单元。
///
/// id 存在完成记录里，发布后不能改名。
class Lesson {
  final String id;
  final String title;
  final String unitId;
  final LessonKind kind;

  /// 本课知识点。测验为空，出题范围是整个单元。
  final List<String> itemKeys;
  final List<AtlasTable> tables;
  final String mnemonic;

  const Lesson({
    required this.id,
    required this.title,
    required this.unitId,
    required this.kind,
    required this.itemKeys,
    required this.tables,
    required this.mnemonic,
  });

  bool get isTest => kind == LessonKind.test;
}

/// 一个单元：一章，大章拆成几个，小章合并。最后一个节点是测验。
class LessonUnit {
  final String id;
  final String title;
  final List<String> chapterIds;
  final List<Lesson> lessons;

  const LessonUnit({
    required this.id,
    required this.title,
    required this.chapterIds,
    required this.lessons,
  });

  ChapterStage get stage => ChapterStages.ofChapter(chapterIds.first)!;

  List<Chapter> get chapters => [
    for (final id in chapterIds) Chapters.byId(id)!,
  ];

  /// 普通课，不含测验。
  List<Lesson> get regularLessons => [
    for (final lesson in lessons)
      if (!lesson.isTest) lesson,
  ];

  List<String> get itemKeys => [
    for (final lesson in lessons) ...lesson.itemKeys,
  ];

  int completedCount(Set<String> completed) =>
      lessons.where((lesson) => completed.contains(lesson.id)).length;

  bool isCompleted(Set<String> completed) =>
      lessons.every((lesson) => completed.contains(lesson.id));
}

class LessonPath {
  LessonPath._();

  /// 按学习顺序排列。
  static final List<LessonUnit> units = _buildUnits();

  static final List<Lesson> lessons = [
    for (final unit in units) ...unit.lessons,
  ];

  static final Map<String, Lesson> _byId = {
    for (final lesson in lessons) lesson.id: lesson,
  };

  static final Map<String, LessonUnit> _unitById = {
    for (final unit in units) unit.id: unit,
  };

  static Lesson? byId(String id) => _byId[id];

  static LessonUnit unitOf(Lesson lesson) => _unitById[lesson.unitId]!;

  static LessonUnit? unitById(String id) => _unitById[id];

  static List<LessonUnit> unitsOfStage(String stageId) => [
    for (final unit in units)
      if (unit.stage.id == stageId) unit,
  ];

  /// 单元在本阶段里排第几，从 1 起。
  static int unitNumberInStage(LessonUnit unit) =>
      unitsOfStage(unit.stage.id).indexOf(unit) + 1;

  /// 最靠前的未完成节点。全部完成时为空。
  static Lesson? current(Set<String> completed) {
    for (final lesson in lessons) {
      if (!completed.contains(lesson.id)) return lesson;
    }
    return null;
  }

  /// 已完成的随时能点；未完成的只有最靠前的那个能点。
  static bool isUnlocked(Lesson lesson, Set<String> completed) {
    return completed.contains(lesson.id) || current(completed)?.id == lesson.id;
  }

  /// 旧版本用户的一次性迁移：本课知识点都已有卡片就算完成；
  /// 一个单元的普通课全部完成，测验也算完成。
  static Set<String> completedFromIntroduced(Set<String> introduced) {
    final done = <String>{};
    for (final unit in units) {
      final regular = unit.regularLessons;
      for (final lesson in regular) {
        if (lesson.itemKeys.every(introduced.contains)) done.add(lesson.id);
      }
      if (regular.every((lesson) => done.contains(lesson.id))) {
        for (final lesson in unit.lessons) {
          if (lesson.isTest) done.add(lesson.id);
        }
      }
    }
    return done;
  }
}

List<LessonUnit> _buildUnits() {
  final tianGanTable = _table(tianGanAtlas(), '天干属性');
  final diZhiAtlasChapter = diZhiAtlas();
  final diZhiTable = _table(diZhiAtlasChapter, '地支属性');
  final fingerTable = _table(diZhiAtlasChapter, '十二支指诀');
  final relations = xingChongHeHaiAtlas();
  final changSheng = changShengAtlas();
  final yaoGua = yaoGuaAtlas();
  final guaTable = _table(guaAtlas(), '卦名与卦象');
  final yongShenTable = _table(yongShenAtlas(), '用神');

  final zhiJoint = {for (final row in diZhi) row['name']!: row['fingerJoint']!};

  final units = <LessonUnit>[];

  void unit(
    String id,
    String title,
    List<String> chapterIds,
    List<_LessonDraft> drafts,
  ) {
    units.add(
      LessonUnit(
        id: id,
        title: title,
        chapterIds: chapterIds,
        lessons: [
          for (final draft in drafts)
            Lesson(
              id: draft.id,
              title: draft.title,
              unitId: id,
              kind: LessonKind.lesson,
              itemKeys: draft.itemKeys,
              tables: draft.tables,
              mnemonic: draft.mnemonic,
            ),
          Lesson(
            id: '${id}_test',
            title: '$title测验',
            unitId: id,
            kind: LessonKind.test,
            itemKeys: const [],
            tables: const [],
            mnemonic: '',
          ),
        ],
      ),
    );
  }

  _LessonDraft ganPair(String id, List<String> gans, String mnemonic) {
    return _LessonDraft(
      id: id,
      title: '${gans.join()} · 五行阴阳',
      itemKeys: [
        for (final gan in gans) ...['gan_wuxing:$gan', 'gan_yinyang:$gan'],
      ],
      tables: [
        _rows(tianGanTable, ['天干', '五行', '阴阳'], gans),
      ],
      mnemonic: mnemonic,
    );
  }

  _LessonDraft zhiElement(String id, List<String> zhis, String mnemonic) {
    return _LessonDraft(
      id: id,
      title: '${zhis.join()} · 五行阴阳',
      itemKeys: [
        for (final zhi in zhis) ...['zhi_wuxing:$zhi', 'zhi_yinyang:$zhi'],
      ],
      tables: [
        _rows(diZhiTable, ['地支', '五行', '阴阳'], zhis),
      ],
      mnemonic: mnemonic,
    );
  }

  _LessonDraft finger(
    String id,
    String title,
    List<String> zhis,
    String mnemonic,
  ) {
    return _LessonDraft(
      id: id,
      title: title,
      itemKeys: [
        for (final zhi in zhis) ...[
          'finger_forward:$zhi',
          'finger_reverse:${zhiJoint[zhi]}',
        ],
      ],
      tables: [
        _rows(fingerTable, ['地支', '指节'], zhis),
      ],
      mnemonic: mnemonic,
    );
  }

  _LessonDraft stages(String id, String title, List<String> names) {
    return _LessonDraft(
      id: id,
      title: title,
      itemKeys: [
        for (final name in names)
          '${KnowledgeCatalog.changShengStageType}:$name',
      ],
      tables: changSheng.tables,
      mnemonic: '${names.join('、')}。从日支五行的长生起点按地支顺数到爻支。',
    );
  }

  _LessonDraft guaHalf(String id, String palace, List<String> names) {
    return _LessonDraft(
      id: id,
      title: '$palace宫 · ${names.join(' ')}',
      itemKeys: [
        for (final name in names) ...[
          'gua_to_xiang:$name',
          'xiang_to_gua:${getGuaXiang(name)}',
        ],
      ],
      tables: [_rows(guaTable, guaTable.columns, names)],
      mnemonic: '$palace宫：${names.join('、')}。卦象前一个字是上卦，后一个字是下卦。',
    );
  }

  _LessonDraft yongShen(
    String id,
    String title,
    List<String> matters,
    String mnemonic,
  ) {
    return _LessonDraft(
      id: id,
      title: title,
      itemKeys: [
        for (final matter in matters)
          '${KnowledgeCatalog.yongShenType}:$matter',
      ],
      tables: [_rows(yongShenTable, yongShenTable.columns, matters)],
      mnemonic: mnemonic,
    );
  }

  unit(
    'wuxing_shengke',
    '五行生克',
    ['wuxing_shengke'],
    [_fromGroup('wuxing_sheng'), _fromGroup('wuxing_ke')],
  );

  unit(
    'tiangan',
    '天干',
    ['tiangan'],
    [
      ganPair('tiangan_jia_ding', [
        '甲',
        '乙',
        '丙',
        '丁',
      ], '甲乙东方木，丙丁南方火；甲丙为阳，乙丁为阴。'),
      ganPair('tiangan_wu_gui', [
        '戊',
        '己',
        '庚',
        '辛',
        '壬',
        '癸',
      ], '戊己中央土，庚辛西方金，壬癸北方水；戊庚壬为阳，己辛癸为阴。'),
      _fromGroup('tiangan_direction'),
      _fromGroup('tiangan_season'),
      _fromGroup('tiangan_month'),
      _fromGroup('tiangan_time'),
    ],
  );

  unit(
    'dizhi_shuxing',
    '地支 · 属性',
    ['dizhi'],
    [
      zhiElement('dizhi_mu_huo', ['寅', '卯', '巳', '午'], '寅卯木，巳午火；寅午为阳，卯巳为阴。'),
      zhiElement('dizhi_jin_shui', ['申', '酉', '亥', '子'], '申酉金，亥子水；申子为阳，酉亥为阴。'),
      zhiElement('dizhi_tu', ['辰', '戌', '丑', '未'], '辰戌丑未土；辰戌为阳，丑未为阴。'),
    ],
  );

  unit(
    'dizhi_shikong',
    '地支 · 时空',
    ['dizhi'],
    [
      _fromGroup('dizhi_direction'),
      _fromGroup('dizhi_season'),
      _fromGroup('dizhi_month'),
      _fromGroup('dizhi_time'),
      _fromGroup('dizhi_hour'),
    ],
  );

  unit(
    'dizhi_zhijue',
    '地支 · 指诀',
    ['dizhi'],
    [
      finger('zhijue_yin_wei', '寅到未', [
        '寅',
        '卯',
        '辰',
        '巳',
        '午',
        '未',
      ], '寅在食指根部，沿食指往上到巳在指尖，午在中指指尖，未在无名指指尖。'),
      finger('zhijue_shen_chou', '申到丑', [
        '申',
        '酉',
        '戌',
        '亥',
        '子',
        '丑',
      ], '申在小指指尖，沿小指往下到亥在根部，子在无名指根部，丑在中指根部。'),
    ],
  );

  unit(
    'xingchonghehai',
    '刑冲合害',
    ['xingchonghehai'],
    [
      _fromGroup('liuhe'),
      _LessonDraft(
        id: 'sanhe_xing',
        title: '三合与刑',
        itemKeys: [
          for (final item in KnowledgeCatalog.itemsForTypes([
            'zhi_sanhe',
            'zhi_sanxing',
            'zhi_zixing',
          ]))
            item.itemKey,
        ],
        tables: [
          for (final name in ['三合', '三刑', '自刑']) _table(relations, name),
        ],
        mnemonic:
            '申子辰合水，亥卯未合木，寅午戌合火，巳酉丑合金；'
            '寅巳申、丑戌未、子卯相刑；辰午酉亥自刑。',
      ),
      _fromGroup('liuchong'),
      _fromGroup('liuhai'),
      _fromGroup('poxiang'),
    ],
  );

  unit(
    'changsheng',
    '十二长生',
    ['changsheng'],
    [
      _fromGroup('changsheng_start', tables: changSheng.tables),
      stages('changsheng_zhang_wang', '长生到帝旺', changShengCycle.sublist(0, 5)),
      stages('changsheng_shuai_yang', '衰到养', changShengCycle.sublist(5)),
    ],
  );

  unit(
    'yaogua_kongwang',
    '摇卦与空亡',
    ['yaogua', 'kongwang'],
    [
      _LessonDraft(
        id: 'yaogua_coins',
        title: '铜钱四种结果',
        itemKeys: [
          for (final outcome in yaoGuaOutcomes)
            '${KnowledgeCatalog.yaoGuaType}:${outcome.name}',
        ],
        tables: [_table(yaoGua, '铜钱结果')],
        mnemonic: '三背老阳，两背一字少阴，一背两字少阳，三字老阴。',
      ),
      _LessonDraft(
        id: 'yaogua_lines',
        title: '六次装爻',
        itemKeys: [
          for (final yao in yaoLineNames) '${KnowledgeCatalog.yaoGuaType}:$yao',
        ],
        tables: [_table(yaoGua, '装爻顺序')],
        mnemonic: '从下往上装：第一次初爻，第二次二爻，依次到第六次上爻。',
      ),
      _fromGroup('kongwang'),
    ],
  );

  const palaces = [
    ('qian', '乾'),
    ('kun', '坤'),
    ('zhen', '震'),
    ('xun', '巽'),
    ('kan', '坎'),
    ('li', '离'),
    ('gen', '艮'),
    ('dui', '兑'),
  ];
  final guaNames = getAllGuaNames();
  for (var pair = 0; pair < 4; pair++) {
    final drafts = <_LessonDraft>[];
    for (final i in [pair * 2, pair * 2 + 1]) {
      final (slug, palace) = palaces[i];
      final names = guaNames.sublist(i * 8, i * 8 + 8);
      if (names.first != palace) {
        throw StateError('$palace宫的宫首不对: ${names.first}');
      }
      drafts
        ..add(guaHalf('gua_${slug}_1', palace, names.sublist(0, 4)))
        ..add(guaHalf('gua_${slug}_2', palace, names.sublist(4)));
    }
    final first = palaces[pair * 2];
    final second = palaces[pair * 2 + 1];
    unit('gua_${first.$1}${second.$1}', '六十四卦 · ${first.$2}${second.$2}', [
      'gua64',
    ], drafts);
  }

  unit(
    'zhuanggua',
    '装卦',
    ['guagong', 'shiying', 'liuqin'],
    [_fromGroup('guagong'), _fromGroup('shiying'), _fromGroup('liuqin')],
  );

  unit(
    'yongshen_wangxiang',
    '用神与旺相',
    ['yongshen', 'wangxiang'],
    [
      yongShen('yongshen_cai_guan', '用神 · 妻财官鬼', [
        '钱财',
        '妻子',
        '丈夫',
        '官职',
        '疾病',
      ], '钱财、妻子取妻财；丈夫、官职、疾病取官鬼。'),
      yongShen('yongshen_fu_zi_xiong', '用神 · 父母子孙兄弟', [
        '父母',
        '文书学业',
        '房屋车船',
        '子女',
        '医药',
        '兄弟朋友',
        '自己',
      ], '父母、文书学业、房屋车船取父母；子女、医药取子孙；兄弟朋友取兄弟；测自己取世爻。'),
      _fromGroup('wangxiang'),
    ],
  );

  _validate(units);
  return units;
}

class _LessonDraft {
  final String id;
  final String title;
  final List<String> itemKeys;
  final List<AtlasTable> tables;
  final String mnemonic;

  const _LessonDraft({
    required this.id,
    required this.title,
    required this.itemKeys,
    required this.tables,
    required this.mnemonic,
  });
}

/// 和现有小组内容一致的课，直接沿用小组的知识点、表和口诀。
_LessonDraft _fromGroup(String groupId, {List<AtlasTable>? tables}) {
  final group = StudyGroups.byId(groupId);
  if (group == null) throw StateError('没有小组 $groupId');
  return _LessonDraft(
    id: group.id,
    title: group.title,
    itemKeys: group.itemKeys,
    tables: tables ?? group.tables,
    mnemonic: group.mnemonic,
  );
}

void _validate(List<LessonUnit> units) {
  final ids = <String>{};
  final owners = <String, String>{};
  for (final unit in units) {
    if (unit.lessons.isEmpty || !unit.lessons.last.isTest) {
      throw StateError('单元最后一个节点必须是测验: ${unit.id}');
    }
    for (final lesson in unit.lessons) {
      if (!ids.add(lesson.id)) throw StateError('重复节点: ${lesson.id}');
      if (lesson.isTest) continue;
      if (lesson.itemKeys.isEmpty) throw StateError('节点没有知识点: ${lesson.id}');
      for (final key in lesson.itemKeys) {
        if (KnowledgeCatalog.byKey(key) == null) {
          throw StateError('${lesson.id} 引用了不存在的知识点 $key');
        }
        final previous = owners[key];
        if (previous != null) {
          throw StateError('$key 同时属于 $previous 和 ${lesson.id}');
        }
        owners[key] = lesson.id;
      }
    }
  }
}

AtlasTable _table(AtlasChapter chapter, String title) {
  return chapter.tables.firstWhere(
    (table) => table.title == title,
    orElse: () => throw StateError('${chapter.title}没有表 $title'),
  );
}

/// 按 [firstColumnValues] 的顺序挑出行，只留 [columns] 这几列。
AtlasTable _rows(
  AtlasTable source,
  List<String> columns,
  List<String> firstColumnValues,
) {
  final indexes = [
    for (final column in columns) source.columns.indexOf(column),
  ];
  if (indexes.contains(-1)) {
    throw StateError('${source.title}缺少列 $columns');
  }
  final byFirst = {for (final row in source.rows) row.first: row};
  return AtlasTable(
    title: source.title,
    columns: columns,
    rows: [
      for (final value in firstColumnValues)
        [
          for (final i in indexes)
            (byFirst[value] ??
                (throw StateError('${source.title}没有 $value 这一行')))[i],
        ],
    ],
  );
}
