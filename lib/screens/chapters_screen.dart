import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/chapters.dart';
import '../data/knowledge_catalog.dart';
import '../data/study_groups.dart';
import '../models/srs_card.dart';
import '../services/srs_scheduler.dart';
import '../services/storage_service.dart';
import '../services/sync/sync_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/tactile.dart';
import 'chapter_detail_screen.dart';

/// 按三段列出章节。当前学到的段默认展开，点卡片进入详情。
class ChaptersScreen extends StatefulWidget {
  const ChaptersScreen({super.key});

  @override
  State<ChaptersScreen> createState() => _ChaptersScreenState();
}

class _ChaptersScreenState extends State<ChaptersScreen> {
  final _scrollController = ScrollController();
  final _stageKeys = {
    for (final stage in ChapterStages.all) stage.id: GlobalKey(),
  };

  Map<String, SrsCard> _cards = {};
  bool _loading = true;
  bool _userTouchedStages = false;
  final Set<String> _expanded = {ChapterStages.symbols.id};
  String _focusedStageId = ChapterStages.symbols.id;

  @override
  void initState() {
    super.initState();
    SyncEngine.dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SyncEngine.dataVersion.removeListener(_load);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cards = await StorageService.loadCards();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
      if (_userTouchedStages) return;
      final currentId = StudyGroups.next(cards.keys.toSet())?.chapterId;
      final stage = ChapterStages.ofChapter(currentId);
      if (stage == null) return;
      _expanded
        ..clear()
        ..add(stage.id);
      _focusedStageId = stage.id;
    });
  }

  Future<void> _open(Chapter chapter) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChapterDetailScreen(chapter: chapter),
      ),
    );
    if (mounted) await _load();
  }

  void _toggle(ChapterStage stage) {
    setState(() {
      _userTouchedStages = true;
      if (_expanded.contains(stage.id)) {
        _expanded.remove(stage.id);
      } else {
        _expanded.add(stage.id);
        _focusedStageId = stage.id;
      }
    });
  }

  void _focusStage(ChapterStage stage) {
    setState(() {
      _userTouchedStages = true;
      _expanded.add(stage.id);
      _focusedStageId = stage.id;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final box = _stageKeys[stage.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final reveal = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0);
      final position = _scrollController.position;
      final next = (reveal.offset - _StagePillsHeader.extent)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      final reduce = MediaQuery.disableAnimationsOf(context);
      if (reduce || (next - position.pixels).abs() < 1) {
        position.jumpTo(next);
      } else {
        position.animateTo(
          next,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SafeArea(bottom: false, child: SizedBox.expand());
    }
    final chapters = _chapterViews();
    final byStage = {
      for (final stage in ChapterStages.all)
        stage.id: [
          for (final view in chapters)
            if (stage.chapterIds.contains(view.chapter.id)) view,
        ],
    };
    final masteredChapters = chapters
        .where((view) => view.status == _ChapterStatus.mastered)
        .length;
    final itemCounts = SrsScheduler.count(
      KnowledgeCatalog.items.map((item) => item.itemKey),
      _cards,
    );
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverToBoxAdapter(
              child: _OverviewCard(
                masteredChapters: masteredChapters,
                totalChapters: chapters.length,
                itemCounts: itemCounts,
                chapters: chapters,
                stages: [
                  for (final stage in ChapterStages.all)
                    (stage, byStage[stage.id]!),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StagePillsHeader(
              focusedId: _focusedStageId,
              stages: [
                for (final stage in ChapterStages.all)
                  (stage, byStage[stage.id]!),
              ],
              onTap: _focusStage,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  for (final stage in ChapterStages.all)
                    _StageSection(
                      key: _stageKeys[stage.id],
                      index: ChapterStages.all.indexOf(stage),
                      stage: stage,
                      chapters: byStage[stage.id]!,
                      expanded: _expanded.contains(stage.id),
                      onToggle: () => _toggle(stage),
                      onOpen: _open,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<_ChapterView> _chapterViews() {
    final currentId = StudyGroups.next(_cards.keys.toSet())?.chapterId;
    final chapters = Chapters.all;
    return [
      for (var i = 0; i < chapters.length; i++)
        _ChapterView(
          chapter: chapters[i],
          index: i + 1,
          counts: SrsScheduler.count(chapters[i].itemKeys, _cards),
          current: chapters[i].id == currentId,
        ),
    ];
  }
}

class _OverviewCard extends StatelessWidget {
  final int masteredChapters;
  final int totalChapters;
  final SrsCounts itemCounts;
  final List<_ChapterView> chapters;
  final List<(ChapterStage, List<_ChapterView>)> stages;

  const _OverviewCard({
    required this.masteredChapters,
    required this.totalChapters,
    required this.itemCounts,
    required this.chapters,
    required this.stages,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TactileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border, width: 1.5),
                ),
                child: Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: scheme.secondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '研习总览',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.primary.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      '从基础到断卦',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: ShapeDecoration(
                  color: scheme.secondaryContainer,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: AppColors.border.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                ),
                child: Text(
                  '掌握 $masteredChapters/$totalChapters 章',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '知识点',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    Text(
                      '${itemCounts.mastered}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      ' / ${itemCounts.total}',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _ChapterTicks(chapters: chapters),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final (stage, views) in stages)
                      Expanded(
                        child: _StageLegend(stage: stage, chapters: views),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterTicks extends StatelessWidget {
  final List<_ChapterView> chapters;

  const _ChapterTicks({required this.chapters});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 14,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.border, width: 2),
      ),
      child: Row(
        children: [
          for (var i = 0; i < chapters.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _tickColor(chapters[i], scheme),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _tickColor(_ChapterView view, ColorScheme scheme) {
    return switch (view.status) {
      _ChapterStatus.mastered => scheme.secondary,
      _ChapterStatus.current || _ChapterStatus.learning => AppColors.cheese,
      _ChapterStatus.notStarted => Colors.transparent,
    };
  }
}

class _StageLegend extends StatelessWidget {
  final ChapterStage stage;
  final List<_ChapterView> chapters;

  const _StageLegend({required this.stage, required this.chapters});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mood = _stageMood(chapters);
    final color = switch (mood) {
      _StageMood.mastered => scheme.secondary,
      _StageMood.active => AppColors.learningBorder,
      _StageMood.pending => scheme.outline,
    };
    final mastered = chapters
        .where((view) => view.status == _ChapterStatus.mastered)
        .length;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '${stage.pill} $mastered/${chapters.length}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _StagePillsHeader extends SliverPersistentHeaderDelegate {
  static const extent = 78.0;

  final String focusedId;
  final List<(ChapterStage, List<_ChapterView>)> stages;
  final ValueChanged<ChapterStage> onTap;

  const _StagePillsHeader({
    required this.focusedId,
    required this.stages,
    required this.onTap,
  });

  @override
  double get maxExtent => extent;

  @override
  double get minExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: AppColors.page,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            for (var i = 0; i < stages.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _StagePill(
                  stage: stages[i].$1,
                  chapters: stages[i].$2,
                  focused: stages[i].$1.id == focusedId,
                  onTap: () => onTap(stages[i].$1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StagePillsHeader oldDelegate) {
    if (oldDelegate.focusedId != focusedId) return true;
    if (oldDelegate.stages.length != stages.length) return true;
    for (var i = 0; i < stages.length; i++) {
      final next = stages[i].$2;
      final previous = oldDelegate.stages[i].$2;
      if (next.length != previous.length) return true;
      for (var j = 0; j < next.length; j++) {
        if (next[j].status != previous[j].status) return true;
      }
    }
    return false;
  }
}

class _StagePill extends StatefulWidget {
  final ChapterStage stage;
  final List<_ChapterView> chapters;
  final bool focused;
  final VoidCallback onTap;

  const _StagePill({
    required this.stage,
    required this.chapters,
    required this.focused,
    required this.onTap,
  });

  @override
  State<_StagePill> createState() => _StagePillState();
}

class _StagePillState extends State<_StagePill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mood = _stageMood(widget.chapters);
    final mastered = widget.chapters
        .where((view) => view.status == _ChapterStatus.mastered)
        .length;
    final detail = switch (mood) {
      _StageMood.mastered => '$mastered/${widget.chapters.length} 已通',
      _StageMood.active => '$mastered/${widget.chapters.length} 进行',
      _StageMood.pending => '$mastered/${widget.chapters.length} 未学',
    };
    final (
      Color fill,
      Color border,
      Color titleColor,
      Color detailColor,
    ) = widget.focused
        ? (
            scheme.secondaryContainer,
            AppColors.border,
            scheme.onSecondaryContainer,
            scheme.secondary,
          )
        : switch (mood) {
            _StageMood.pending => (
              AppColors.unseenBg,
              AppColors.unseenBorder,
              scheme.outline,
              scheme.outline,
            ),
            _ => (
              AppColors.card,
              AppColors.border.withValues(alpha: 0.45),
              scheme.primary,
              scheme.secondary,
            ),
          };
    const depth = 3.0;
    final sink = _pressed ? depth : 0.0;
    return Semantics(
      button: true,
      selected: widget.focused,
      label: '${widget.stage.pill}，$detail',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: depth),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(0, sink, 0),
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
            decoration: ShapeDecoration(
              color: fill,
              shape: StadiumBorder(side: BorderSide(color: border, width: 2)),
              shadows: [
                BoxShadow(
                  color: widget.focused ? AppColors.shadow : border,
                  offset: Offset(0, depth - sink),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.stage.pill,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: titleColor),
                ),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: detailColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StageSection extends StatelessWidget {
  final int index;
  final ChapterStage stage;
  final List<_ChapterView> chapters;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<Chapter> onOpen;

  const _StageSection({
    super.key,
    required this.index,
    required this.stage,
    required this.chapters,
    required this.expanded,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mood = _stageMood(chapters);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final (Color fill, Color border) = switch (mood) {
      _StageMood.mastered => (
        Color.alphaBlend(
          scheme.secondaryContainer.withValues(alpha: 0.45),
          AppColors.card,
        ),
        AppColors.masteredBorder.withValues(alpha: 0.55),
      ),
      _StageMood.active => (AppColors.card, AppColors.border),
      _StageMood.pending => (AppColors.unseenBg, AppColors.unseenBorder),
    };
    final mastered = chapters
        .where((view) => view.status == _ChapterStatus.mastered)
        .length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border, width: 2),
        ),
        child: Column(
          children: [
            Semantics(
              button: true,
              expanded: expanded,
              label: '${stage.title}，$mastered/${chapters.length}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Row(
                  children: [
                    _StageIndexBadge(index: index, mood: mood),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${stage.title}（$mastered/${chapters.length}）',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: mood == _StageMood.pending
                                  ? scheme.onSurfaceVariant
                                  : scheme.primary,
                            ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _StageStatusPill(mood: mood),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: motion,
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.border.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Icon(
                          Icons.expand_more,
                          size: 16,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: motion,
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        children: [
                          for (var i = 0; i < chapters.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            _ChapterTile(
                              view: chapters[i],
                              onTap: () => onOpen(chapters[i].chapter),
                            ),
                          ],
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageIndexBadge extends StatelessWidget {
  final int index;
  final _StageMood mood;

  const _StageIndexBadge({required this.index, required this.mood});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const labels = ['一', '二', '三'];
    final (Color fill, Color foreground) = switch (mood) {
      _StageMood.mastered => (scheme.secondary, scheme.onSecondary),
      _StageMood.active => (AppColors.cheese, scheme.primary),
      _StageMood.pending => (AppColors.unseenBorder, AppColors.card),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        color: fill,
        shape: const StadiumBorder(
          side: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Text(
        '阶段${labels[index]}',
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}

class _StageStatusPill extends StatelessWidget {
  final _StageMood mood;

  const _StageStatusPill({required this.mood});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (
      String label,
      Color fill,
      Color foreground,
      IconData? icon,
    ) = switch (mood) {
      _StageMood.mastered => (
        '已全通',
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        Icons.check,
      ),
      _StageMood.active => (
        '进行中',
        AppColors.learningBg,
        AppColors.learningText,
        null,
      ),
      _StageMood.pending => ('未开始', AppColors.unseenBg, scheme.outline, null),
    };
    return Pill(
      label: label,
      icon: icon,
      background: fill,
      foreground: foreground,
      border: AppColors.border.withValues(alpha: 0.25),
    );
  }
}

class _ChapterTile extends StatelessWidget {
  final _ChapterView view;
  final VoidCallback onTap;

  const _ChapterTile({required this.view, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = view.status == _ChapterStatus.notStarted;
    final current = view.status == _ChapterStatus.current;
    final (
      Color circle,
      Color badgeBg,
      Color badgeFg,
      String badge,
      IconData? badgeIcon,
    ) = switch (view.status) {
      _ChapterStatus.mastered => (
        scheme.secondaryContainer,
        scheme.secondary,
        scheme.onSecondary,
        '已掌握 ${view.counts.mastered}/${view.counts.total}',
        Icons.check,
      ),
      _ChapterStatus.current => (
        AppColors.cheese,
        scheme.primary,
        scheme.onPrimary,
        view.counts.mastered == 0
            ? '学习中'
            : '学习中 ${view.counts.mastered}/${view.counts.total}',
        null,
      ),
      _ChapterStatus.learning => (
        scheme.surfaceContainerHigh,
        AppColors.learningBg,
        AppColors.learningText,
        '学习中 ${view.counts.mastered}/${view.counts.total}',
        null,
      ),
      _ChapterStatus.notStarted => (
        AppColors.unseenBg,
        AppColors.unseenBg,
        scheme.outline,
        '未开始',
        null,
      ),
    };
    final line = view.chapter.summary.split('\n').first.trim();
    return TactileCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      radius: 18,
      depth: current ? 4 : 3,
      color: muted ? AppColors.unseenBg : AppColors.card,
      borderColor: current
          ? AppColors.honey
          : muted
          ? AppColors.unseenBorder
          : AppColors.border,
      shadowColor: muted
          ? AppColors.unseenShadow.withValues(alpha: 0.35)
          : AppColors.border,
      borderWidth: current ? 2.5 : 2,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: circle,
              shape: BoxShape.circle,
              border: Border.all(
                color: muted ? AppColors.unseenBorder : AppColors.border,
                width: 1.5,
              ),
            ),
            child: Text(
              view.index.toString().padLeft(2, '0'),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: muted ? scheme.outline : scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      view.chapter.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: muted ? scheme.onSurfaceVariant : scheme.primary,
                      ),
                    ),
                    Pill(
                      label: badge,
                      icon: badgeIcon,
                      background: badgeBg,
                      foreground: badgeFg,
                      border: muted
                          ? AppColors.unseenBorder
                          : AppColors.border.withValues(alpha: 0.25),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '口诀：「$line」',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: muted ? scheme.outline : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: current ? AppColors.cheese : scheme.surfaceContainer,
              shape: BoxShape.circle,
              border: Border.all(
                color: current
                    ? AppColors.border
                    : AppColors.border.withValues(alpha: 0.35),
              ),
            ),
            child: Icon(
              current ? Icons.play_arrow_rounded : Icons.chevron_right,
              size: 18,
              color: muted ? scheme.outline : scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

enum _ChapterStatus { mastered, current, learning, notStarted }

enum _StageMood { mastered, active, pending }

class _ChapterView {
  final Chapter chapter;
  final int index;
  final SrsCounts counts;
  final bool current;

  const _ChapterView({
    required this.chapter,
    required this.index,
    required this.counts,
    required this.current,
  });

  _ChapterStatus get status {
    if (counts.total > 0 && counts.mastered == counts.total) {
      return _ChapterStatus.mastered;
    }
    if (current) return _ChapterStatus.current;
    if (counts.unseen == counts.total) return _ChapterStatus.notStarted;
    return _ChapterStatus.learning;
  }
}

_StageMood _stageMood(List<_ChapterView> chapters) {
  if (chapters.isNotEmpty &&
      chapters.every((view) => view.status == _ChapterStatus.mastered)) {
    return _StageMood.mastered;
  }
  if (chapters.any((view) => view.status != _ChapterStatus.notStarted)) {
    return _StageMood.active;
  }
  return _StageMood.pending;
}
