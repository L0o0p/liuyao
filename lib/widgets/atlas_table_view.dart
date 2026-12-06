import 'package:flutter/material.dart';

import '../data/atlas_tables.dart';
import '../theme/app_theme.dart';
import 'tactile.dart';
import 'di_zhi_chart.dart';
import 'di_zhi_direction_chart.dart';
import 'di_zhi_liuhe_chart.dart';
import 'di_zhi_month_chart.dart';
import 'di_zhi_time_chart.dart';
import 'tian_gan_chart.dart';
import 'tian_gan_direction_chart.dart';
import 'wu_xing_diagram.dart';
import 'yao_gua_guide.dart';

/// 一章的口诀卡和全部对照表卡。点选一行会高亮，地支指诀和属性表联动。
class AtlasChapterView extends StatefulWidget {
  final AtlasChapter chapter;

  const AtlasChapterView({super.key, required this.chapter});

  @override
  State<AtlasChapterView> createState() => _AtlasChapterViewState();
}

class _AtlasChapterViewState extends State<AtlasChapterView> {
  String? _selectedLead;
  final _keys = <String, GlobalKey>{};

  GlobalKey _key(String scope, String lead) {
    return _keys.putIfAbsent('$scope:$lead', GlobalKey.new);
  }

  void _select(String lead, String message, {String? revealScope}) {
    setState(() {
      _selectedLead = lead;
    });
    showAppToast(context, message);
    final scope = revealScope;
    if (scope == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _key(scope, lead).currentContext;
      if (ctx == null || !ctx.mounted) return;
      final reduce = MediaQuery.disableAnimationsOf(ctx);
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.2,
        duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final tables = widget.chapter.tables;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpringEntry(
          delay: const Duration(milliseconds: 80),
          child: MnemonicCard(
            title: '${widget.chapter.title}核心口诀',
            text: widget.chapter.summary,
          ),
        ),
        if (widget.chapter.title == '天干') ...[
          const SizedBox(height: 12),
          const SpringEntry(
            delay: Duration(milliseconds: 120),
            child: TactileCard(child: TianGanYinYangChart()),
          ),
        ],
        if (widget.chapter.title == '地支') ...[
          const SizedBox(height: 12),
          const SpringEntry(
            delay: Duration(milliseconds: 120),
            child: TactileCard(child: DiZhiYinYangChart()),
          ),
        ],
        for (var i = 0; i < tables.length; i++) ...[
          const SizedBox(height: 12),
          SpringEntry(
            delay: Duration(milliseconds: 140 + i * 60),
            child: tables[i].title == '十二支指诀'
                ? JointLookupCard(
                    table: tables[i],
                    selectedLead: _selectedLead,
                    rowKey: (lead) => _key('joint', lead),
                    onSelect: (row) {
                      final joint = _jointParts(row.length > 1 ? row[1] : '');
                      _select(
                        row.first,
                        '${row.first}：${joint.$1} ${joint.$2}'.trim(),
                        revealScope: 'row',
                      );
                    },
                  )
                : AtlasTableCard(
                    table: tables[i],
                    selectedLead: _selectedLead,
                    rowKey: (lead) => _key('row', lead),
                    onSelect: (row) {
                      final rest = row.length < 2
                          ? ''
                          : row
                                .sublist(1)
                                .where((c) => c.isNotEmpty)
                                .join(' / ');
                      _select(
                        row.first,
                        rest.isEmpty ? row.first : '【${row.first}】$rest',
                        revealScope: 'joint',
                      );
                    },
                  ),
          ),
        ],
      ],
    );
  }
}

/// 便签风格的口诀卡。点灯泡会读出口诀。
class MnemonicCard extends StatefulWidget {
  final String title;
  final String text;

  const MnemonicCard({super.key, required this.title, required this.text});

  @override
  State<MnemonicCard> createState() => _MnemonicCardState();
}

class _MnemonicCardState extends State<MnemonicCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tap;

  @override
  void initState() {
    super.initState();
    _tap = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  void _hint() {
    _tap.forward(from: 0).then((_) {
      if (mounted) _tap.reverse();
    });
    final line = widget.text.split('。').first;
    showAppToast(context, '口诀：$line');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TactileCard(
          color: scheme.surface,
          shadowColor: AppColors.border,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: '提示口诀',
                    child: GestureDetector(
                      onTap: _hint,
                      child: AnimatedBuilder(
                        animation: _tap,
                        builder: (context, child) {
                          final t = Curves.easeOutBack.transform(_tap.value);
                          return Transform.rotate(
                            angle: t * 0.55,
                            child: Transform.scale(
                              scale: 1 + t * 0.18,
                              child: child,
                            ),
                          );
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDE047),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.border),
                            boxShadow: const [
                              BoxShadow(
                                color: AppColors.border,
                                offset: Offset(0, 1.5),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.lightbulb,
                            size: 17,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  widget.text,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: -4,
          left: 24,
          child: Container(
            width: 32,
            height: 14,
            decoration: BoxDecoration(
              color: scheme.tertiaryFixedDim.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 带标题的对照表卡。列多时右上角可以点一下横滑。
class AtlasTableCard extends StatefulWidget {
  final AtlasTable table;
  final String? selectedLead;
  final ValueChanged<List<String>>? onSelect;
  final GlobalKey Function(String lead)? rowKey;

  const AtlasTableCard({
    super.key,
    required this.table,
    this.selectedLead,
    this.onSelect,
    this.rowKey,
  });

  @override
  State<AtlasTableCard> createState() => _AtlasTableCardState();
}

class _AtlasTableCardState extends State<AtlasTableCard> {
  final _scroll = ScrollController();
  var _canScroll = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_refreshOverflow);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshOverflow();
    });
  }

  @override
  void dispose() {
    _scroll.removeListener(_refreshOverflow);
    _scroll.dispose();
    super.dispose();
  }

  void _refreshOverflow() {
    if (!_scroll.hasClients) return;
    final can = _scroll.position.maxScrollExtent > 8;
    if (can != _canScroll) {
      setState(() {
        _canScroll = can;
      });
    }
  }

  void _nudgeScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final next = position.pixels + 160;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 280);
    if (next >= position.maxScrollExtent - 8) {
      _scroll.animateTo(0, duration: duration, curve: Curves.easeOutCubic);
    } else {
      _scroll.animateTo(
        next.clamp(0, position.maxScrollExtent),
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TactileCard(
      color: scheme.surface,
      shadowColor: AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: widget.table.title,
            trailing: _canScroll
                ? GestureDetector(
                    onTap: _nudgeScroll,
                    child: Pill(
                      label: '可左右滑动',
                      icon: Icons.swap_horiz,
                      background: scheme.surfaceContainer,
                      foreground: scheme.onSurfaceVariant,
                      border: AppColors.border.withValues(alpha: 0.3),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          AtlasTableView(
            table: widget.table,
            controller: _scroll,
            selectedLead: widget.selectedLead,
            onSelect: widget.onSelect,
            rowKey: widget.rowKey,
          ),
        ],
      ),
    );
  }
}

/// 十二支指诀：两列掌诀胶囊，点选后和属性表联动。
class JointLookupCard extends StatelessWidget {
  final AtlasTable table;
  final String? selectedLead;
  final ValueChanged<List<String>>? onSelect;
  final GlobalKey Function(String lead)? rowKey;

  const JointLookupCard({
    super.key,
    required this.table,
    this.selectedLead,
    this.onSelect,
    this.rowKey,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TactileCard(
      color: scheme.surface,
      shadowColor: AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: table.title,
            trailing: Pill(
              label: '掌诀 · 点击联动',
              background: scheme.surfaceContainerHigh,
              foreground: scheme.primary.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < table.rows.length; i += 2)
            Padding(
              padding: EdgeInsets.only(
                bottom: i + 2 < table.rows.length ? 10 : 0,
              ),
              child: Row(
                children: [
                  Expanded(child: _jointCell(table.rows[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < table.rows.length
                        ? _jointCell(table.rows[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _jointCell(List<String> row) {
    final lead = row.first;
    final joint = _jointParts(row.length > 1 ? row[1] : '');
    return KeyedSubtree(
      key: rowKey?.call(lead),
      child: _JointPill(
        lead: lead,
        finger: joint.$1,
        joint: joint.$2,
        selected: selectedLead == lead,
        onTap: onSelect == null ? null : () => onSelect!(row),
      ),
    );
  }
}

class _JointPill extends StatefulWidget {
  final String lead;
  final String finger;
  final String joint;
  final bool selected;
  final VoidCallback? onTap;

  const _JointPill({
    required this.lead,
    required this.finger,
    required this.joint,
    required this.selected,
    this.onTap,
  });

  @override
  State<_JointPill> createState() => _JointPillState();
}

class _JointPillState extends State<_JointPill> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      label: '${widget.lead}，${widget.finger} ${widget.joint}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null
            ? null
            : (_) => setState(() => _pressed = true),
        onTapUp: widget.onTap == null
            ? null
            : (_) => setState(() => _pressed = false),
        onTapCancel: widget.onTap == null
            ? null
            : () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, selected ? -2 : 0, 0),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.highlight
                : scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppColors.border
                  : AppColors.border.withValues(alpha: 0.15),
              width: 2,
            ),
            boxShadow: [
              if (selected)
                BoxShadow(
                  color: AppColors.highlightRing,
                  spreadRadius: _pressed ? 1 : 2,
                ),
              BoxShadow(
                color: AppColors.border.withValues(
                  alpha: selected ? 0.18 : 0.08,
                ),
                offset: Offset(0, selected ? 4 : 1.5),
                blurRadius: selected ? 8 : 0,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  widget.lead,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: scheme.primary,
                    fontSize: 16,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.finger,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.joint.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.joint,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 课前卡里的天干表只剩五行和阴阳，换成取象图。手册里的全表仍是对照表。
bool _isTianGanYinYang(AtlasTable table) {
  if (table.title != '天干属性' || table.columns.length != 3) return false;
  return table.columns.toSet().containsAll(['天干', '五行', '阴阳']);
}

/// 天干方位课只剩天干和方位两列，换成上南下北的方位盘。
bool _isTianGanDirection(AtlasTable table) {
  if (table.title != '天干属性' || table.columns.length != 2) return false;
  return table.columns.toSet().containsAll(['天干', '方位']);
}

/// 课前卡里的地支表只剩五行和阴阳，换成取象图。手册里的全表仍是对照表。
bool _isDiZhiYinYang(AtlasTable table) {
  if (table.title != '地支属性' || table.columns.length != 3) return false;
  return table.columns.toSet().containsAll(['地支', '五行', '阴阳']);
}

/// 地支方位课只剩地支和方位两列，换成上南下北的方位盘。
bool _isDiZhiDirection(AtlasTable table) {
  if (table.title != '地支属性' || table.columns.length != 2) return false;
  return table.columns.toSet().containsAll(['地支', '方位']);
}

/// 地支月份课只剩地支和月份两列，换成四季方位轮。
bool _isDiZhiMonth(AtlasTable table) {
  if (table.title != '地支属性' || table.columns.length != 2) return false;
  return table.columns.toSet().containsAll(['地支', '月份']);
}

/// 地支时辰、钟点课换成同一只昼夜时钟。
bool _isDiZhiClock(AtlasTable table) {
  if (table.title != '地支属性' || table.columns.length != 2) return false;
  final columns = table.columns.toSet();
  return columns.containsAll(['地支', '时辰']) || columns.containsAll(['地支', '钟点']);
}

/// 表头是圆角底条，每行是一张小卡片。列多时横向滚动。
class AtlasTableView extends StatelessWidget {
  final AtlasTable table;
  final ScrollController? controller;
  final String? selectedLead;
  final ValueChanged<List<String>>? onSelect;
  final GlobalKey Function(String lead)? rowKey;

  const AtlasTableView({
    super.key,
    required this.table,
    this.controller,
    this.selectedLead,
    this.onSelect,
    this.rowKey,
  });

  @override
  Widget build(BuildContext context) {
    if (table.title == '铜钱结果') return const YaoGuaCoinList();
    if (table.title == '装爻顺序') return const YaoGuaOrderList();
    if (table.title == '五行相生') {
      return const WuXingDiagram(relation: WuXingRelation.sheng);
    }
    if (table.title == '五行相克') {
      return const WuXingDiagram(relation: WuXingRelation.ke);
    }
    if (_isTianGanYinYang(table)) {
      return TianGanYinYangChart(
        stems: {for (final row in table.rows) row.first},
      );
    }
    if (_isTianGanDirection(table)) {
      return const TianGanDirectionChart();
    }
    if (_isDiZhiYinYang(table)) {
      return DiZhiYinYangChart(
        branches: {for (final row in table.rows) row.first},
      );
    }
    if (_isDiZhiDirection(table)) {
      return const DiZhiDirectionChart();
    }
    if (_isDiZhiMonth(table)) {
      return const DiZhiMonthChart();
    }
    if (_isDiZhiClock(table)) {
      return const DiZhiTimeChart();
    }
    if (table.title == '六合') {
      return const DiZhiLiuHeChart();
    }
    final scheme = Theme.of(context).colorScheme;
    final columnCount = table.columns.length;
    final headerStyle = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant);
    final gap = TableRow(
      children: List.filled(columnCount, const SizedBox(height: 6)),
    );

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                children: [
                  for (final column in table.columns)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        column,
                        style: headerStyle,
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
              for (final row in table.rows) ...[
                gap,
                TableRow(
                  decoration: _rowDecoration(scheme, row.first),
                  children: [
                    for (var i = 0; i < row.length; i++)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onSelect == null ? null : () => onSelect!(row),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: KeyedSubtree(
                            key: i == 0 ? rowKey?.call(row.first) : null,
                            child: Center(
                              child: _Cell(text: row[i], lead: i == 0),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _rowDecoration(ColorScheme scheme, String lead) {
    final selected = selectedLead != null && selectedLead == lead;
    return BoxDecoration(
      color: selected ? AppColors.highlight : scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: selected
            ? AppColors.highlightRing
            : AppColors.border.withValues(alpha: 0.15),
        width: 2,
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.border.withValues(alpha: selected ? 0.22 : 0.12),
          offset: Offset(0, selected ? 4 : 1.5),
          blurRadius: selected ? 8 : 0,
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  final String text;

  /// 第一列是这一行的主键，字更大更粗。
  final bool lead;

  const _Cell({required this.text, required this.lead});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = WuXingColors.byName[text];
    if (colors != null && !lead) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: ShapeDecoration(
          color: colors.background,
          shape: StadiumBorder(side: BorderSide(color: colors.border)),
        ),
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colors.foreground),
        ),
      );
    }
    if ((text == '阴' || text == '阳') && !lead) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: ShapeDecoration(
          color: text == '阳'
              ? scheme.surfaceContainerHighest
              : scheme.surfaceContainerHigh,
          shape: const StadiumBorder(),
        ),
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: scheme.primary),
        ),
      );
    }
    final style = lead
        ? Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(color: scheme.primary)
        : Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: scheme.primary);
    return Text(text, style: style, textAlign: TextAlign.center);
  }
}

(String, String) _jointParts(String raw) {
  final parts = raw
      .split(RegExp(r'\s*[-–—]\s*'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length >= 2) {
    return (parts.first, parts.sublist(1).join(' '));
  }
  return (raw, '');
}
