import 'ba_gua.dart';
import 'di_zhi.dart';
import 'gua_data.dart';
import 'gua_gong.dart';
import 'kong_wang.dart';
import 'liu_qin.dart';
import 'shi_ying.dart';
import 'yao_gua.dart';
import 'yong_shen.dart';
import 'tian_gan.dart';
import 'wu_xing.dart';
import 'zhi_relations.dart';

class AtlasTable {
  final String title;
  final List<String> columns;
  final List<List<String>> rows;
  final String? note;

  const AtlasTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.note,
  });
}

class AtlasChapter {
  final String title;
  final String summary;
  final List<AtlasTable> tables;

  const AtlasChapter({
    required this.title,
    required this.summary,
    required this.tables,
  });
}

/// 按学习顺序排列。
List<AtlasChapter> buildAtlasChapters() {
  return [
    wuXingAtlas(),
    tianGanAtlas(),
    diZhiAtlas(),
    xingChongHeHaiAtlas(),
    changShengAtlas(),
    yaoGuaAtlas(),
    baGuaAtlas(),
    kongWangAtlas(),
    guaAtlas(),
    naJiaAtlas(),
    shiYingAtlas(),
    guaGongAtlas(),
    liuQinAtlas(),
    yongShenAtlas(),
    wangXiangAtlas(),
  ];
}

AtlasChapter wuXingAtlas() {
  return AtlasChapter(
    title: '五行生克',
    summary: '木生火，火生土，土生金，金生水，水生木。木克土，土克水，水克火，火克金，金克木。',
    tables: [
      // 这两张表在手册和课前卡里画成五行图（WuXingDiagram），行数据给出题用。
      AtlasTable(
        title: '五行相生',
        columns: ['五行', '所生'],
        rows: [
          for (final entry in wuXingSheng.entries) [entry.key, entry.value],
        ],
      ),
      AtlasTable(
        title: '五行相克',
        columns: ['五行', '所克'],
        rows: [
          for (final entry in wuXingKe.entries) [entry.key, entry.value],
        ],
      ),
    ],
  );
}

AtlasChapter tianGanAtlas() {
  return AtlasChapter(
    title: '天干',
    summary: '甲乙东方木，丙丁南方火，戊己中央土，庚辛西方金，壬癸北方水。',
    tables: [
      AtlasTable(
        title: '天干属性',
        columns: ['天干', '阴阳', '五行', '方位', '季节', '月份', '时辰'],
        rows: [
          for (final row in tianGan)
            [
              row['name']!,
              row['yinYang']!,
              row['wuXing']!,
              row['direction']!,
              row['season']!,
              row['month']!,
              row['time']!,
            ],
        ],
      ),
    ],
  );
}

AtlasChapter diZhiAtlas() {
  return AtlasChapter(
    title: '地支',
    summary: '寅卯木，巳午火，申酉金，亥子水，辰戌丑未土。子起阳阴相间，每支固定在一个指节上。',
    tables: [
      AtlasTable(
        title: '地支属性',
        columns: ['地支', '阴阳', '五行', '方位', '季节', '月份', '时辰', '时段'],
        rows: [
          for (final row in diZhi)
            [
              row['name']!,
              row['yinYang']!,
              row['wuXing']!,
              row['direction']!,
              row['season']!,
              row['month']!,
              row['time']!,
              row['hour']!,
            ],
        ],
      ),
      AtlasTable(
        title: '十二支指诀',
        columns: ['地支', '指节'],
        rows: [
          for (final row in diZhi) [row['name']!, row['fingerJoint']!],
        ],
      ),
    ],
  );
}

AtlasChapter xingChongHeHaiAtlas() {
  return AtlasChapter(
    title: '刑冲合害',
    summary: '六合六对，三合四局，六冲六对；另有三刑、自刑、六害、相破（实战少用，附于下方供查阅）。',
    tables: [
      AtlasTable(
        title: '六合',
        columns: ['地支', '相合'],
        rows: [
          for (final entry in liuHe.entries) [entry.key, entry.value],
        ],
      ),
      const AtlasTable(
        title: '三合',
        columns: ['组合', '局'],
        rows: [
          ['申 子 辰', '水'],
          ['亥 卯 未', '木'],
          ['寅 午 戌', '火'],
          ['巳 酉 丑', '金'],
        ],
      ),
      AtlasTable(
        title: '六冲',
        columns: ['地支', '相冲'],
        rows: [
          for (final zhi in diZhiCycle) [zhi, liuChongOf(zhi)],
        ],
      ),
      const AtlasTable(
        title: '三刑',
        note: '六爻实际预测中较少使用刑、害、破，以下仅作查阅保留，不设练习题。',
        columns: ['组合', '名称'],
        rows: [
          ['寅 巳 申', '无恩之刑'],
          ['丑 戌 未', '持势之刑'],
          ['子 卯', '无礼之刑'],
        ],
      ),
      AtlasTable(
        title: '自刑',
        columns: ['地支'],
        rows: [
          for (final zhi in ziXing.keys) [zhi],
        ],
      ),
      AtlasTable(
        title: '六害',
        columns: ['地支', '相害'],
        rows: [
          for (final entry in liuHai.entries) [entry.key, entry.value],
        ],
      ),
      AtlasTable(
        title: '相破',
        columns: ['地支', '相破'],
        rows: [
          for (final entry in poXiang.entries) [entry.key, entry.value],
        ],
      ),
    ],
  );
}

AtlasChapter changShengAtlas() {
  return AtlasChapter(
    title: '十二长生',
    summary: '看日支的五行，从该五行的长生起点沿地支顺数到爻支。',
    tables: [
      AtlasTable(
        title: '阶段顺序',
        columns: ['次序', '阶段'],
        rows: [
          for (var i = 0; i < changShengCycle.length; i++)
            ['${i + 1}', changShengCycle[i]],
        ],
      ),
      AtlasTable(
        title: '长生起点',
        columns: ['五行', '长生所在'],
        rows: [
          for (final entry in wuXingChangShengStart.entries)
            [entry.key, entry.value],
        ],
      ),
    ],
  );
}

List<String> _kongWangRow(String head) {
  final days = daysInXun('甲$head');
  return [
    '甲$head旬',
    '${days.first.text}至${days.last.text}',
    kongWangOf('甲', head)!,
  ];
}

AtlasChapter kongWangAtlas() {
  return AtlasChapter(
    title: '算空亡',
    summary: '从日干倒着数到甲，日支退同样的位数得到旬首，再往回数两位。',
    tables: [
      AtlasTable(
        title: '旬空',
        columns: ['旬', '日柱', '空亡'],
        rows: [for (final head in xunHeadBranches) _kongWangRow(head)],
      ),
    ],
  );
}

AtlasChapter yaoGuaAtlas() {
  return AtlasChapter(
    title: '摇卦方法',
    summary: yaoGuaMnemonic,
    tables: [
      AtlasTable(
        title: '铜钱结果',
        columns: ['摇出', '爻', '动静', '记号', '变化'],
        rows: [
          for (final outcome in yaoGuaOutcomes)
            [
              outcome.shortFace,
              outcome.name,
              outcome.role,
              outcome.mark,
              outcome.change,
            ],
        ],
      ),
      AtlasTable(
        title: '装爻顺序',
        columns: ['第几次', '爻位', '爻位说明'],
        rows: [
          for (var i = 0; i < yaoLineNames.length; i++)
            ['第${yaoGuaOrdinals[i]}次', yaoLineNames[i], yaoLineNotes[i]],
        ],
      ),
    ],
  );
}

AtlasChapter baGuaAtlas() {
  return AtlasChapter(
    title: '八经卦与成卦',
    summary: baGuaMnemonic,
    tables: [
      AtlasTable(
        title: '八经卦',
        columns: ['卦', '象', '符号', '口诀', '五行'],
        rows: [
          for (final info in baGuaList)
            [info.name, info.nature, info.symbol, info.mnemonic, info.wuXing],
        ],
      ),
    ],
  );
}

AtlasChapter naJiaAtlas() {
  return AtlasChapter(
    title: '纳甲装地支',
    summary: naJiaMnemonic,
    tables: [
      AtlasTable(
        title: '纳甲装地支',
        columns: ['经卦', '阴阳', '下卦（初二三爻）', '上卦（四五上爻）'],
        rows: [
          for (final info in baGuaList)
            [
              info.fullLabel,
              info.isYang ? '阳顺' : '阴逆',
              info.innerZhi.join(' '),
              info.outerZhi.join(' '),
            ],
        ],
      ),
    ],
  );
}

AtlasChapter guaGongAtlas() {
  return AtlasChapter(
    title: '寻找卦宫',
    summary: renGongMnemonic,
    tables: [
      const AtlasTable(
        title: '认宫诀',
        columns: ['世次', '认宫法'],
        rows: [
          ['本宫 / 一世 / 二世 / 三世', '一二三六外卦宫（上卦即卦宫）'],
          ['四世 / 五世 / 游魂', '四五游魂内变更（下卦三爻全反）'],
          ['归魂', '归魂内卦是本宫（下卦即卦宫）'],
        ],
      ),
      AtlasTable(
        title: '八宫卦序',
        columns: ['宫', '八卦'],
        rows: [
          for (final palace in palaceNames)
            [palaceAnswer(palace), guasInPalace(palace).join('、')],
        ],
      ),
    ],
  );
}

AtlasChapter shiYingAtlas() {
  final names = getAllGuaNames();
  return AtlasChapter(
    title: '寻世应',
    summary: xunShiMnemonic,
    tables: [
      const AtlasTable(
        title: '寻世诀',
        columns: ['上下卦对比', '世次', '世应位置'],
        rows: [
          ['天地人全同', '本宫（六世）', '世上爻，应三爻'],
          ['仅地爻不同', '一世', '世初爻，应四爻'],
          ['仅天爻相同', '二世', '世二爻，应五爻'],
          ['天地人全异', '三世', '世三爻，应上爻'],
          ['仅地爻相同', '四世', '世四爻，应初爻'],
          ['仅天爻不同', '五世', '世五爻，应二爻'],
          ['仅人爻相同', '游魂', '世四爻，应初爻'],
          ['仅人爻不同', '归魂', '世三爻，应上爻'],
        ],
      ),
      AtlasTable(
        title: '世次',
        columns: ['世次', '世爻', '应爻'],
        rows: [
          for (var i = 0; i < shiCiNames.length; i++)
            [
              shiCiNames[i],
              yaoPositionNames[shiYaoIndex[i]],
              yaoPositionNames[(shiYaoIndex[i] + 3) % yaoPositionNames.length],
            ],
        ],
      ),
      AtlasTable(
        title: '八宫卦序',
        columns: ['宫', '八卦'],
        rows: [
          for (var i = 0; i < palaceNames.length; i++)
            [
              '${palaceNames[i]}宫',
              names
                  .sublist(
                    i * shiCiNames.length,
                    i * shiCiNames.length + shiCiNames.length,
                  )
                  .join('、'),
            ],
        ],
      ),
    ],
  );
}

AtlasChapter liuQinAtlas() {
  const relations = [
    ('生我', '父母'),
    ('比和', '兄弟'),
    ('我生', '子孙'),
    ('我克', '妻财'),
    ('克我', '官鬼'),
  ];
  return AtlasChapter(
    title: '寻六亲',
    summary: '以卦宫五行为我，看爻五行和宫五行的生克。',
    tables: [
      AtlasTable(
        title: '六亲',
        columns: ['关系', '六亲'],
        rows: [
          for (final relation in relations) [relation.$1, relation.$2],
        ],
      ),
      AtlasTable(
        title: '八宫五行',
        columns: ['宫', '五行'],
        rows: [
          for (final palace in palaceNames) [palace, palaceWuXing[palace]!],
        ],
      ),
    ],
  );
}

AtlasChapter yongShenAtlas() {
  return AtlasChapter(
    title: '定用神',
    summary: '先看所测之事，再取对应的六亲；测自己取世爻。',
    tables: [
      AtlasTable(
        title: '用神',
        columns: ['所测', '用神'],
        rows: [
          for (final matter in yongShenMatters)
            [matter.matter, matter.yongShen],
        ],
      ),
    ],
  );
}

AtlasChapter wangXiangAtlas() {
  const relations = [
    ('同我', '旺'),
    ('我生', '相'),
    ('生我', '休'),
    ('克我', '囚'),
    ('我克', '死'),
  ];
  return AtlasChapter(
    title: '判断旺相',
    summary: '以月令五行为我，看爻五行和月令的生克。',
    tables: [
      AtlasTable(
        title: '旺相休囚死',
        columns: ['关系', '状态'],
        rows: [
          for (final relation in relations) [relation.$1, relation.$2],
        ],
      ),
    ],
  );
}

AtlasChapter guaAtlas() {
  return AtlasChapter(
    title: '六十四卦',
    summary: '卦象两个字，前一个是上卦，后一个是下卦。',
    tables: [
      AtlasTable(
        title: '卦名与卦象',
        columns: ['卦名', '卦象', '符号'],
        rows: [
          for (final entry in guaMap.entries)
            [entry.key, entry.value, getGuaSymbol(entry.value)],
        ],
      ),
    ],
  );
}
