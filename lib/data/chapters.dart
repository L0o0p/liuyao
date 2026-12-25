import 'atlas_tables.dart';
import 'knowledge_catalog.dart';

/// 一章：对照表加上本章要练的题型。
///
/// 按题型而不是模块圈定知识点：天干、地支两章横跨原来按属性分的几个模块。
/// 模块 id 和卡片键都不受影响。
class Chapter {
  final String id;
  final AtlasChapter atlas;
  final List<String> questionTypes;

  /// 每答完这么多题提示休息。只影响界面，不写进度。
  final int? restEvery;

  const Chapter({
    required this.id,
    required this.atlas,
    required this.questionTypes,
    this.restEvery,
  });

  String get title => atlas.title;

  String get summary => atlas.summary;

  /// 本章知识点，保持目录顺序。
  List<KnowledgeItem> get items =>
      KnowledgeCatalog.itemsForTypes(questionTypes);

  List<String> get itemKeys => [for (final item in items) item.itemKey];
}

class Chapters {
  Chapters._();

  /// 按学习顺序排列。
  static final List<Chapter> all = _buildChapters();

  static Chapter? byId(String id) {
    for (final chapter in all) {
      if (chapter.id == id) return chapter;
    }
    return null;
  }

  static const _legacyXingHaiPoTypes = {
    'zhi_sanxing',
    'zhi_zixing',
    'zhi_liuhai',
    'zhi_poxiang',
  };

  /// 题型所属的章节。目录里的每个题型都恰好属于一章，由单测保证。
  /// 旧的十二长生题型和已归档的刑害破题型已不在目录里，仍归到对应章。
  static Chapter? forQuestionType(String questionType) {
    if (questionType == KnowledgeCatalog.legacyChangShengType) {
      return byId('changsheng');
    }
    if (_legacyXingHaiPoTypes.contains(questionType)) {
      return byId('xingchonghehai');
    }
    for (final chapter in all) {
      if (chapter.questionTypes.contains(questionType)) return chapter;
    }
    return null;
  }
}

/// 章节面板上的一段。三段拼起来必须正好是 [Chapters.all] 的顺序。
class ChapterStage {
  final String id;
  final String title;

  /// 顶部胶囊上的短名。
  final String pill;
  final List<String> chapterIds;

  const ChapterStage({
    required this.id,
    required this.title,
    required this.pill,
    required this.chapterIds,
  });

  List<Chapter> get chapters => [
    for (final id in chapterIds) Chapters.byId(id)!,
  ];
}

class ChapterStages {
  ChapterStages._();

  static const symbols = ChapterStage(
    id: 'symbols',
    title: '符号基础',
    pill: '符号要素',
    chapterIds: [
      'wuxing_shengke',
      'tiangan',
      'dizhi',
      'xingchonghehai',
      'changsheng',
    ],
  );

  static const casting = ChapterStage(
    id: 'casting',
    title: '起卦装盘',
    pill: '起卦装盘',
    chapterIds: [
      'yaogua',
      'bagua',
      'kongwang',
      'gua64',
      'najia',
      'shiying',
      'guagong',
      'liuqin',
    ],
  );

  static const reading = ChapterStage(
    id: 'reading',
    title: '断卦实战',
    pill: '断卦实战',
    chapterIds: ['yongshen', 'wangxiang'],
  );

  static const all = [symbols, casting, reading];

  static ChapterStage? ofChapter(String? chapterId) {
    if (chapterId == null) return null;
    for (final stage in all) {
      if (stage.chapterIds.contains(chapterId)) return stage;
    }
    return null;
  }
}

List<Chapter> _buildChapters() {
  return [
    Chapter(
      id: 'wuxing_shengke',
      atlas: wuXingAtlas(),
      questionTypes: const ['wuxing_sheng', 'wuxing_ke'],
    ),
    Chapter(
      id: 'tiangan',
      atlas: tianGanAtlas(),
      questionTypes: const [
        'gan_wuxing',
        'gan_yinyang',
        'gan_direction',
        'gan_season',
      ],
    ),
    Chapter(
      id: 'dizhi',
      atlas: diZhiAtlas(),
      questionTypes: const [
        'zhi_wuxing',
        'zhi_yinyang',
        'zhi_direction',
        'zhi_season',
        'zhi_month',
        'zhi_hour',
        'finger_forward',
        'finger_reverse',
      ],
    ),
    Chapter(
      id: 'xingchonghehai',
      atlas: xingChongHeHaiAtlas(),
      questionTypes: const [
        'zhi_liuhe',
        'zhi_sanhe',
        'zhi_liuchong',
      ],
    ),
    Chapter(
      id: 'changsheng',
      atlas: changShengAtlas(),
      questionTypes: const [
        KnowledgeCatalog.changShengStageType,
        KnowledgeCatalog.changShengStartType,
      ],
    ),
    Chapter(
      id: 'yaogua',
      atlas: yaoGuaAtlas(),
      questionTypes: const [KnowledgeCatalog.yaoGuaType],
    ),
    Chapter(
      id: 'bagua',
      atlas: baGuaAtlas(),
      questionTypes: const [KnowledgeCatalog.baGuaType],
    ),
    Chapter(
      id: 'kongwang',
      atlas: kongWangAtlas(),
      questionTypes: const [KnowledgeCatalog.kongWangType],
    ),
    Chapter(
      id: 'gua64',
      atlas: guaAtlas(),
      questionTypes: const ['gua_to_xiang', 'xiang_to_gua'],
      restEvery: KnowledgeCatalog.module('64gua')?.partSize,
    ),
    Chapter(
      id: 'najia',
      atlas: naJiaAtlas(),
      questionTypes: const [KnowledgeCatalog.naJiaType],
    ),
    Chapter(
      id: 'shiying',
      atlas: shiYingAtlas(),
      questionTypes: const [KnowledgeCatalog.shiYingType],
    ),
    Chapter(
      id: 'guagong',
      atlas: guaGongAtlas(),
      questionTypes: const [KnowledgeCatalog.guaGongType],
    ),
    Chapter(
      id: 'liuqin',
      atlas: liuQinAtlas(),
      questionTypes: const [KnowledgeCatalog.liuQinType],
    ),
    Chapter(
      id: 'yongshen',
      atlas: yongShenAtlas(),
      questionTypes: const [KnowledgeCatalog.yongShenType],
    ),
    Chapter(
      id: 'wangxiang',
      atlas: wangXiangAtlas(),
      questionTypes: const [KnowledgeCatalog.wangXiangType],
    ),
  ];
}
