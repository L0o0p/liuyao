import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/data/chapters.dart';
import 'package:liuyao/data/knowledge_catalog.dart';
import 'package:liuyao/data/lesson_path.dart';
import 'package:liuyao/models/srs_card.dart';
import 'package:liuyao/services/local_store.dart';
import 'package:liuyao/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('14 个单元、60 个节点，每条知识点恰好属于一个普通课', () {
    expect(LessonPath.units, hasLength(14));
    expect(LessonPath.lessons, hasLength(60));
    final owners = <String, List<String>>{};
    for (final lesson in LessonPath.lessons) {
      for (final key in lesson.itemKeys) {
        owners.putIfAbsent(key, () => []).add(lesson.id);
      }
    }
    for (final item in KnowledgeCatalog.items) {
      expect(owners[item.itemKey], hasLength(1), reason: item.itemKey);
    }
    expect(owners.length, KnowledgeCatalog.items.length);
  });

  test('节点 id 唯一；每个单元以测验结尾，测验之外每课 4 到 12 条，带表和口诀', () {
    expect(
      LessonPath.lessons.map((lesson) => lesson.id).toSet(),
      hasLength(LessonPath.lessons.length),
    );
    for (final unit in LessonPath.units) {
      expect(unit.lessons.last.isTest, isTrue, reason: unit.id);
      expect(unit.lessons.where((lesson) => lesson.isTest), hasLength(1));
      expect(unit.regularLessons.length, greaterThanOrEqualTo(2));
      for (final lesson in unit.regularLessons) {
        expect(
          lesson.itemKeys.length,
          inInclusiveRange(4, 12),
          reason: lesson.id,
        );
        expect(lesson.tables, isNotEmpty, reason: lesson.id);
        expect(lesson.tables.every((t) => t.rows.isNotEmpty), isTrue);
        expect(lesson.mnemonic, isNotEmpty, reason: lesson.id);
      }
    }
  });

  test('单元按章节学习顺序排列，阶段和章节页的三段一致', () {
    final chapterIds = Chapters.all.map((chapter) => chapter.id).toList();
    var last = 0;
    for (final unit in LessonPath.units) {
      for (final id in unit.chapterIds) {
        final index = chapterIds.indexOf(id);
        expect(index, greaterThanOrEqualTo(last), reason: unit.id);
        last = index;
      }
      final chapterKeys = {
        for (final chapter in unit.chapters) ...chapter.itemKeys,
      };
      expect(chapterKeys.containsAll(unit.itemKeys), isTrue, reason: unit.id);
    }
    expect(
      LessonPath.units.expand((unit) => unit.chapterIds).toSet(),
      chapterIds.toSet(),
    );
    expect(LessonPath.unitsOfStage('symbols').map((unit) => unit.id), [
      'wuxing_shengke',
      'tiangan',
      'dizhi_shuxing',
      'dizhi_shikong',
      'dizhi_zhijue',
      'xingchonghehai',
      'changsheng',
    ]);
    expect(LessonPath.unitsOfStage('reading').single.id, 'yongshen_wangxiang');
  });

  test('天干前两课按干对切，五行和阴阳一起学', () {
    final tianGan = LessonPath.unitById('tiangan')!;
    expect(tianGan.lessons.map((lesson) => lesson.title), [
      '甲乙丙丁 · 五行阴阳',
      '戊己庚辛壬癸 · 五行阴阳',
      '天干方位',
      '天干季节',
      '天干测验',
    ]);
    final first = tianGan.lessons.first;
    expect(first.itemKeys, hasLength(8));
    expect(first.itemKeys, containsAll(['gan_wuxing:甲', 'gan_yinyang:丁']));
    expect(first.tables.single.columns, ['天干', '五行', '阴阳']);
    expect(first.tables.single.rows.map((row) => row.first), [
      '甲',
      '乙',
      '丙',
      '丁',
    ]);
  });

  test('指诀和六十四卦每课同时考正反两向', () {
    final finger = LessonPath.byId('zhijue_yin_wei')!;
    expect(finger.itemKeys, contains('finger_forward:寅'));
    expect(finger.itemKeys, contains('finger_reverse:食指 - 根部'));

    final qian = LessonPath.byId('gua_qian_2')!;
    expect(qian.title, '乾宫 · 观 剥 晋 大有');
    expect(qian.itemKeys, contains('gua_to_xiang:大有'));
    expect(qian.itemKeys, contains('xiang_to_gua:火天'));
    expect(LessonPath.unitOf(qian).title, '六十四卦 · 乾坤');
  });

  test('第六单元不设刑害破做题节点，只练六合、三合、六冲', () {
    final unit = LessonPath.unitById('xingchonghehai')!;
    expect(unit.lessons.map((l) => l.id), [
      'liuhe',
      'sanhe',
      'liuchong',
      'xingchonghehai_test',
    ]);
  });

  test('只有最靠前的未完成节点能点，已完成的随时能点', () {
    final first = LessonPath.lessons[0];
    final second = LessonPath.lessons[1];
    final third = LessonPath.lessons[2];
    expect(LessonPath.current({}), first);
    expect(LessonPath.isUnlocked(first, {}), isTrue);
    expect(LessonPath.isUnlocked(second, {}), isFalse);

    final holes = {second.id};
    expect(LessonPath.current(holes), first);
    expect(LessonPath.isUnlocked(second, holes), isTrue);
    expect(LessonPath.isUnlocked(third, holes), isFalse);

    final all = LessonPath.lessons.map((lesson) => lesson.id).toSet();
    expect(LessonPath.current(all), isNull);
  });

  test('迁移：本课知识点都有卡片才算完成，普通课全完成时测验也算完成', () {
    final sheng = LessonPath.byId('wuxing_sheng')!.itemKeys.toSet();
    final ke = LessonPath.byId('wuxing_ke')!.itemKeys.toSet();
    expect(LessonPath.completedFromIntroduced(sheng), {'wuxing_sheng'});
    expect(LessonPath.completedFromIntroduced({...sheng, ...ke}), {
      'wuxing_sheng',
      'wuxing_ke',
      'wuxing_shengke_test',
    });
    final partial = {...sheng}..remove(sheng.first);
    expect(LessonPath.completedFromIntroduced(partial), isEmpty);
  });

  test('从版本 4 升级时按已有卡片点亮节点，之后不再自动点亮', () async {
    final now = DateTime.now();
    String card(String key) => jsonEncode(
      SrsCard(
        itemKey: key,
        state: SrsState.review,
        dueAt: now.add(const Duration(days: 1)),
        intervalDays: 1,
        updatedAt: 1,
      ).toJson(),
    );
    SharedPreferences.setMockInitialValues({
      'schema_version': 4,
      for (final key in LessonPath.byId('wuxing_sheng')!.itemKeys)
        'srs:$key': card(key),
    });
    await StorageService.initialize();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(LocalStore.schemaVersionKey), 6);
    expect(await StorageService.loadCompletedLessons(), {'wuxing_sheng'});

    for (final key in LessonPath.byId('wuxing_ke')!.itemKeys) {
      await prefs.setString('srs:$key', card(key));
    }
    await StorageService.initialize();
    expect(await StorageService.loadCompletedLessons(), {'wuxing_sheng'});

    await StorageService.markLessonCompleted('wuxing_ke');
    expect(await StorageService.loadCompletedLessons(), {
      'wuxing_sheng',
      'wuxing_ke',
    });
    await StorageService.clearAllCards();
    expect(await StorageService.loadCompletedLessons(), isEmpty);
  });
}
