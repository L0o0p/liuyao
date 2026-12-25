import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/chapters.dart';
import 'package:liuyao/data/knowledge_catalog.dart';

void main() {
  test('章节按学习顺序排列', () {
    expect(Chapters.all.map((chapter) => chapter.title).toList(), [
      '五行生克',
      '天干',
      '地支',
      '刑冲合害',
      '十二长生',
      '摇卦方法',
      '八经卦与成卦',
      '算空亡',
      '六十四卦',
      '纳甲装地支',
      '寻世应',
      '寻找卦宫',
      '寻六亲',
      '定用神',
      '判断旺相',
    ]);
    expect(
      Chapters.all.map((chapter) => chapter.id).toSet(),
      hasLength(Chapters.all.length),
    );
  });

  test('章节收成符号、起卦、断卦三段，合起来仍是学习顺序', () {
    expect([
      for (final stage in ChapterStages.all)
        ...stage.chapters.map((chapter) => chapter.id),
    ], Chapters.all.map((chapter) => chapter.id).toList());
    expect(ChapterStages.all.map((stage) => stage.title).toList(), [
      '符号基础',
      '起卦装盘',
      '断卦实战',
    ]);
    expect(ChapterStages.ofChapter('yaogua')!.id, ChapterStages.casting.id);
    expect(ChapterStages.ofChapter('wangxiang')!.title, '断卦实战');
    expect(ChapterStages.ofChapter(null), isNull);
  });

  test('目录里每个题型都恰好映射到一章', () {
    final catalogTypes = KnowledgeCatalog.items
        .map((item) => item.questionType)
        .toSet();
    for (final type in catalogTypes) {
      final owners = Chapters.all
          .where((chapter) => chapter.questionTypes.contains(type))
          .toList();
      expect(owners, hasLength(1), reason: type);
      expect(Chapters.forQuestionType(type), same(owners.single));
    }
    final chapterTypes = {
      for (final chapter in Chapters.all) ...chapter.questionTypes,
    };
    expect(chapterTypes, catalogTypes);
  });

  test('章节合起来正好覆盖全部知识点，键格式不变', () {
    final keys = [for (final chapter in Chapters.all) ...chapter.itemKeys];
    expect(keys.toSet(), hasLength(keys.length));
    expect(
      keys.toSet(),
      KnowledgeCatalog.items.map((item) => item.itemKey).toSet(),
    );
    expect(Chapters.byId('tiangan')!.itemKeys, contains('gan_wuxing:甲'));
    expect(Chapters.byId('dizhi')!.itemKeys, contains('finger_forward:子'));
    expect(Chapters.byId('gua64')!.itemKeys, contains('gua_to_xiang:讼'));
  });

  test('每个模块的知识点都落在章节里', () {
    final chapterKeys = {
      for (final chapter in Chapters.all) ...chapter.itemKeys,
    };
    for (final module in KnowledgeCatalog.modules) {
      for (final item in KnowledgeCatalog.itemsForModule(module.id)) {
        expect(chapterKeys, contains(item.itemKey), reason: module.id);
      }
    }
  });

  test('天干章只含天干，指诀并入地支章', () {
    final tianGan = Chapters.byId('tiangan')!;
    expect(tianGan.items, hasLength(40));
    expect(
      tianGan.questionTypes.every((type) => type.startsWith('gan_')),
      isTrue,
    );
    expect(Chapters.forQuestionType('finger_reverse')!.id, 'dizhi');
    expect(Chapters.forQuestionType('zhi_hour')!.id, 'dizhi');
    expect(Chapters.forQuestionType('zhi_liuchong')!.id, 'xingchonghehai');
    expect(Chapters.forQuestionType('未知题型'), isNull);
    expect(Chapters.forQuestionType('changsheng_stage')!.id, 'changsheng');
    expect(Chapters.forQuestionType('changsheng_start')!.id, 'changsheng');
    expect(Chapters.forQuestionType('changsheng')!.id, 'changsheng');
    expect(Chapters.byId('changsheng')!.items, hasLength(17));
    expect(Chapters.byId('yaogua')!.items, hasLength(4));
    expect(Chapters.byId('bagua')!.items, hasLength(8));
    expect(Chapters.byId('kongwang')!.items, hasLength(6));
    expect(Chapters.byId('najia')!.items, hasLength(8));
    expect(Chapters.byId('guagong')!.items, hasLength(8));
    expect(Chapters.forQuestionType('kongwang')!.id, 'kongwang');
    expect(Chapters.byId('shiying')!.items, hasLength(8));
    expect(Chapters.forQuestionType('shiying')!.id, 'shiying');
    expect(Chapters.byId('liuqin')!.items, hasLength(5));
    expect(Chapters.byId('yongshen')!.items, hasLength(12));
    expect(Chapters.byId('wangxiang')!.items, hasLength(5));
  });

  test('六十四卦章每 16 题休息，其余章节不打断', () {
    expect(Chapters.byId('gua64')!.restEvery, 16);
    expect(Chapters.byId('dizhi')!.restEvery, isNull);
  });

  test('章节表格来自图鉴，地支章同时有属性表和指诀表', () {
    final diZhi = Chapters.byId('dizhi')!;
    expect(diZhi.atlas.tables.map((table) => table.title), ['地支属性', '十二支指诀']);
    expect(diZhi.atlas.tables.last.rows, hasLength(12));
  });

  test('刑冲合害总谱把刑害破放在靠下位置并附小字说明，旧题型仍归该章', () {
    final xing = Chapters.byId('xingchonghehai')!;
    expect(xing.atlas.tables.map((t) => t.title), [
      '六合',
      '三合',
      '六冲',
      '三刑',
      '自刑',
      '六害',
      '相破',
    ]);
    final sanXingTable = xing.atlas.tables.firstWhere((t) => t.title == '三刑');
    expect(sanXingTable.note, isNotNull);
    expect(sanXingTable.note, contains('较少使用刑、害、破'));
    expect(Chapters.forQuestionType('zhi_sanxing')?.id, 'xingchonghehai');
    expect(Chapters.forQuestionType('zhi_liuhai')?.id, 'xingchonghehai');
    expect(Chapters.forQuestionType('zhi_poxiang')?.id, 'xingchonghehai');
  });
}
