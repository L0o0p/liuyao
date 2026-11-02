import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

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

/// 关卡地图：十三章沿 S 形路径排开，当前关弹出开始卡。
class ChaptersScreen extends StatefulWidget {
  const ChaptersScreen({super.key});

  @override
  State<ChaptersScreen> createState() => _ChaptersScreenState();
}

class _ChaptersScreenState extends State<ChaptersScreen> {
  final _scrollController = ScrollController();
  final _viewportKey = GlobalKey();
  final _nodeKeys = {
    for (final chapter in Chapters.all) chapter.id: GlobalKey(),
  };

  Map<String, SrsCard> _cards = {};
  bool _loading = true;
  String? _selectedId;
  String? _focusedId;
  var _didScrollToCurrent = false;
  var _userScrolling = false;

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
    final currentId = StudyGroups.next(cards.keys.toSet())?.chapterId;
    setState(() {
      _cards = cards;
      _loading = false;
      _selectedId ??= currentId ?? Chapters.all.first.id;
      _focusedId ??= _selectedId;
    });
    if (!_didScrollToCurrent) {
      _didScrollToCurrent = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollTo(_selectedId),
      );
    }
  }

  void _scrollTo(String? id) {
    if (id == null || !mounted || !_scrollController.hasClients) return;
    final ctx = _nodeKeys[id]?.currentContext;
    if (ctx == null) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.2,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _open(Chapter chapter) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChapterDetailScreen(chapter: chapter),
      ),
    );
    if (mounted) await _load();
  }

  void _select(_ChapterView view) {
    setState(() {
      _selectedId = view.chapter.id;
      _focusedId = view.chapter.id;
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is UserScrollNotification) {
      _userScrolling = notification.direction != ScrollDirection.idle;
    }
    if (notification is ScrollUpdateNotification && _userScrolling) {
      _syncFocus(haptic: true);
    }
    if (notification is ScrollEndNotification) {
      final haptic = _userScrolling;
      _userScrolling = false;
      _syncFocus(haptic: haptic);
    }
    return false;
  }

  void _syncFocus({required bool haptic}) {
    final next = _chapterAtFocus();
    if (next == null || next == _focusedId) return;
    final crossedStage =
        ChapterStages.ofChapter(_focusedId)?.id !=
        ChapterStages.ofChapter(next)?.id;
    setState(() {
      _focusedId = next;
    });
    if (!haptic) return;
    if (crossedStage) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  String? _chapterAtFocus() {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    final focusY = viewport.localToGlobal(Offset.zero).dy + 64;
    String? current;
    for (final chapter in Chapters.all) {
      final ctx = _nodeKeys[chapter.id]?.currentContext;
      if (ctx == null) continue;
      final node = ctx.findRenderObject();
      if (node is! RenderBox || !node.hasSize) continue;
      if (node.localToGlobal(Offset.zero).dy <= focusY) {
        current = chapter.id;
      }
    }
    return current;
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
    final itemCounts = SrsScheduler.count(
      KnowledgeCatalog.items.map((item) => item.itemKey),
      _cards,
    );
    final streak = SrsScheduler.studyStreakDays(_cards.values, DateTime.now());
    final focused =
        chapters.where((view) => view.chapter.id == _focusedId).firstOrNull ??
        chapters.first;
    final tone = _toneFor(focused.chapter);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final colorDuration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 280);
    var pathIndex = 0;
    return SafeArea(
      bottom: false,
      child: AnimatedContainer(
        duration: colorDuration,
        color: tone.wash,
        child: Column(
          children: [
            _MapHeader(streak: streak, counts: itemCounts, tone: tone),
            _UnitBar(
              stage: ChapterStages.ofChapter(focused.chapter.id)!,
              chapter: focused,
              tone: tone,
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: SingleChildScrollView(
                  key: _viewportKey,
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  child: Column(
                    children: [
                      for (var s = 0; s < ChapterStages.all.length; s++) ...[
                        if (s > 0) const SizedBox(height: 8),
                        _StageBanner(
                          stage: ChapterStages.all[s],
                          chapters: byStage[ChapterStages.all[s].id]!,
                          tone: _toneFor(
                            byStage[ChapterStages.all[s].id]!.first.chapter,
                          ),
                          onAction: () {
                            final views = byStage[ChapterStages.all[s].id]!;
                            final target = views.firstWhere(
                              (view) => view.status != _ChapterStatus.mastered,
                              orElse: () => views.first,
                            );
                            _select(target);
                            _scrollTo(target.chapter.id);
                          },
                        ),
                        const SizedBox(height: 20),
                        for (final view in byStage[ChapterStages.all[s].id]!)
                          _PathStop(
                            view: view,
                            pathIndex: pathIndex++,
                            selected: view.chapter.id == _selectedId,
                            focused: view.chapter.id == _focusedId,
                            tone: _toneFor(view.chapter),
                            nodeKey: _nodeKeys[view.chapter.id],
                            onSelect: () => _select(view),
                            onStart: () => _open(view.chapter),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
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

class _MapHeader extends StatelessWidget {
  final int streak;
  final SrsCounts counts;
  final _MapTone tone;

  const _MapHeader({
    required this.streak,
    required this.counts,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Text(
            '关卡地图',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: scheme.primary),
          ),
          const Spacer(),
          _StatChip(
            icon: Icons.local_fire_department,
            iconColor: streak > 0 ? tone.node : scheme.outline,
            label: '$streak',
          ),
          const SizedBox(width: 8),
          _StatChip(
            icon: Icons.star_rounded,
            iconColor: tone.node,
            label: '${counts.mastered}/${counts.total}',
          ),
        ],
      ),
    );
  }
}

class _UnitBar extends StatelessWidget {
  final ChapterStage stage;
  final _ChapterView chapter;
  final _MapTone tone;

  const _UnitBar({
    required this.stage,
    required this.chapter,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        decoration: BoxDecoration(
          color: tone.banner,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: tone.nodeShadow, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_stageLabel(stage)} · ${stage.title}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tone.onBanner.withValues(alpha: 0.85),
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    chapter.chapter.title,
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: tone.onBanner),
                  ),
                ],
              ),
            ),
            Text(
              '${chapter.index.toString().padLeft(2, '0')} / ${Chapters.all.length}',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: tone.onBanner),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _StatChip({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerLowest,
        shape: StadiumBorder(
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        shadows: const [
          BoxShadow(color: AppColors.unseenBar, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: scheme.primary),
          ),
        ],
      ),
    );
  }
}

class _StageBanner extends StatelessWidget {
  final ChapterStage stage;
  final List<_ChapterView> chapters;
  final _MapTone tone;
  final VoidCallback onAction;

  const _StageBanner({
    required this.stage,
    required this.chapters,
    required this.tone,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mood = _stageMood(chapters);
    final mastered = chapters
        .where((view) => view.status == _ChapterStatus.mastered)
        .length;
    final first = chapters.first.chapter.title;
    final last = chapters.last.chapter.title;
    final (
      Color fill,
      Color border,
      Color shadow,
      String badge,
      IconData badgeIcon,
      String action,
    ) = switch (mood) {
      _StageMood.mastered => (
        Color.alphaBlend(tone.banner.withValues(alpha: 0.35), AppColors.card),
        tone.nodeShadow,
        tone.nodeShadow,
        '已通关',
        Icons.check_circle,
        '复习',
      ),
      _StageMood.active => (
        tone.banner,
        tone.nodeShadow,
        tone.nodeShadow,
        '攻坚进行中',
        Icons.circle,
        '继续',
      ),
      _StageMood.pending => (
        Color.alphaBlend(tone.banner.withValues(alpha: 0.18), AppColors.card),
        tone.node.withValues(alpha: 0.45),
        AppColors.unseenBar,
        '未开始',
        Icons.lock,
        '查看',
      ),
    };
    final titleColor = mood == _StageMood.active
        ? tone.onBanner
        : scheme.primary;
    return TactileCard(
      color: fill,
      borderColor: border,
      shadowColor: shadow,
      depth: 5,
      radius: 16,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: onAction,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Pill(
                  label: badge,
                  icon: badgeIcon,
                  background: mood == _StageMood.pending
                      ? scheme.outline.withValues(alpha: 0.15)
                      : tone.nodeShadow,
                  foreground: mood == _StageMood.pending
                      ? scheme.outline
                      : Colors.white,
                ),
                const SizedBox(height: 6),
                Text(
                  '${_stageLabel(stage)} · ${stage.title}',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineSmall?.copyWith(color: titleColor),
                ),
                const SizedBox(height: 2),
                Text(
                  '$first · $last（$mastered/${chapters.length}）',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: titleColor.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (mood != _StageMood.pending)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                color: scheme.surfaceContainerLowest,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: border.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                ),
                shadows: [BoxShadow(color: shadow, offset: const Offset(0, 3))],
              ),
              child: Text(
                action,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: mood == _StageMood.mastered
                      ? scheme.secondary
                      : scheme.primary,
                ),
              ),
            )
          else
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Icon(Icons.lock, size: 18, color: scheme.outline),
            ),
        ],
      ),
    );
  }
}

class _PathStop extends StatelessWidget {
  final _ChapterView view;
  final int pathIndex;
  final bool selected;
  final bool focused;
  final _MapTone tone;
  final Key? nodeKey;
  final VoidCallback onSelect;
  final VoidCallback onStart;

  const _PathStop({
    required this.view,
    required this.pathIndex,
    required this.selected,
    required this.focused,
    required this.tone,
    this.nodeKey,
    required this.onSelect,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    const pattern = [0.0, -1.0, 1.0, 0.0];
    final shift = pattern[pathIndex % 4];
    return Padding(
      padding: EdgeInsets.only(bottom: selected ? 8 : 28),
      child: Column(
        children: [
          Align(
            alignment: Alignment(shift * 0.62, 0),
            child: KeyedSubtree(
              key: nodeKey,
              child: _Node(
                view: view,
                selected: selected,
                focused: focused,
                tone: tone,
                onTap: selected ? onStart : onSelect,
              ),
            ),
          ),
          if (selected) ...[
            const SizedBox(height: 12),
            _LevelCard(view: view, tone: tone, onStart: onStart),
          ],
        ],
      ),
    );
  }
}

class _Node extends StatelessWidget {
  final _ChapterView view;
  final bool selected;
  final bool focused;
  final _MapTone tone;
  final VoidCallback onTap;

  const _Node({
    required this.view,
    required this.selected,
    required this.focused,
    required this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current =
        view.status == _ChapterStatus.current ||
        (selected && view.status != _ChapterStatus.mastered);
    final (
      Color fill,
      Color border,
      Color shadow,
      Color iconColor,
      IconData icon,
      double size,
      double depth,
    ) = switch (view.status) {
      _ChapterStatus.mastered => (
        tone.node,
        tone.nodeShadow,
        tone.nodeShadow,
        tone.onBanner,
        Icons.check_rounded,
        64.0,
        5.0,
      ),
      _ChapterStatus.current => (
        tone.node,
        Colors.white,
        tone.nodeShadow,
        tone.onBanner,
        Icons.play_arrow_rounded,
        72.0,
        7.0,
      ),
      _ChapterStatus.learning => (
        Color.alphaBlend(tone.node.withValues(alpha: 0.85), AppColors.cheese),
        tone.nodeShadow,
        tone.nodeShadow,
        tone.onBanner,
        Icons.play_arrow_rounded,
        64.0,
        5.0,
      ),
      _ChapterStatus.notStarted => (
        focused
            ? tone.node.withValues(alpha: 0.18)
            : scheme.surfaceContainerLowest,
        focused ? tone.node : scheme.outlineVariant,
        focused ? tone.nodeShadow.withValues(alpha: 0.45) : AppColors.unseenBar,
        focused ? tone.nodeShadow : scheme.primary,
        Icons.flag_rounded,
        64.0,
        4.0,
      ),
    };
    final labelFill = selected && view.status != _ChapterStatus.mastered
        ? tone.banner
        : focused
        ? tone.node.withValues(alpha: 0.16)
        : scheme.surfaceContainerLowest;
    final labelColor = selected && view.status != _ChapterStatus.mastered
        ? tone.onBanner
        : view.status == _ChapterStatus.mastered
        ? tone.nodeShadow
        : focused
        ? tone.nodeShadow
        : scheme.onSurfaceVariant;
    return Column(
      children: [
        if (view.current)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                color: scheme.surfaceContainerLowest,
                shape: const StadiumBorder(
                  side: BorderSide(color: AppColors.border, width: 2),
                ),
                shadows: const [
                  BoxShadow(color: AppColors.border, offset: Offset(0, 3)),
                ],
              ),
              child: Text(
                '从这里继续',
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: scheme.primary),
              ),
            ),
          ),
        Semantics(
          button: true,
          selected: selected,
          label: '${view.index} ${view.chapter.title}',
          child: _RingNode(
            progress: view.counts.total == 0
                ? 0
                : view.counts.mastered / view.counts.total,
            showRing: current,
            color: tone.node,
            child: _RoundMapButton(
              size: size,
              fill: fill,
              border: border,
              shadow: shadow,
              borderWidth: current ? 4 : 2,
              depth: depth,
              onTap: onTap,
              child: Icon(icon, size: current ? 34 : 28, color: iconColor),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: ShapeDecoration(
            color: labelFill,
            shape: StadiumBorder(
              side: BorderSide(
                color: selected
                    ? AppColors.shadow
                    : scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            shadows: [
              BoxShadow(
                color: selected ? AppColors.shadow : AppColors.unseenBar,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                view.index.toString().padLeft(2, '0'),
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: labelColor),
              ),
              const SizedBox(width: 4),
              Text(
                view.chapter.title,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: labelColor),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RingNode extends StatelessWidget {
  final double progress;
  final bool showRing;
  final Color color;
  final Widget child;

  const _RingNode({
    required this.progress,
    required this.showRing,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!showRing) return child;
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(96, 96),
            painter: _RingPainter(
              progress: progress.clamp(0.08, 1),
              track: Theme.of(context).colorScheme.surfaceContainerHighest,
              color: color,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color color;

  const _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      6.2832 * progress,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

class _RoundMapButton extends StatefulWidget {
  final double size;
  final Color fill;
  final Color border;
  final Color shadow;
  final double borderWidth;
  final double depth;
  final VoidCallback onTap;
  final Widget child;

  const _RoundMapButton({
    required this.size,
    required this.fill,
    required this.border,
    required this.shadow,
    required this.borderWidth,
    required this.depth,
    required this.onTap,
    required this.child,
  });

  @override
  State<_RoundMapButton> createState() => _RoundMapButtonState();
}

class _RoundMapButtonState extends State<_RoundMapButton> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final sink = _pressed ? widget.depth : 0.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: Padding(
        padding: EdgeInsets.only(bottom: widget.depth),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          width: widget.size,
          height: widget.size,
          transform: Matrix4.translationValues(0, sink, 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.fill,
            shape: BoxShape.circle,
            border: Border.all(color: widget.border, width: widget.borderWidth),
            boxShadow: [
              BoxShadow(
                color: widget.shadow,
                offset: Offset(0, widget.depth - sink),
              ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  final _ChapterView view;
  final _MapTone tone;
  final VoidCallback onStart;

  const _LevelCard({
    required this.view,
    required this.tone,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = view.chapter.summary.split('。').first.trim();
    final mastered = view.status == _ChapterStatus.mastered;
    return TactileCard(
      color: scheme.surfaceContainerLowest,
      shadowColor: tone.nodeShadow.withValues(alpha: 0.55),
      depth: 5,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Pill(
                  label: '第 ${view.index} 关 · 核心口诀',
                  icon: Icons.local_fire_department,
                  background: tone.node.withValues(alpha: 0.18),
                  foreground: tone.nodeShadow,
                  border: tone.node.withValues(alpha: 0.35),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '已掌握 ${view.counts.mastered}/${view.counts.total}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            view.chapter.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tone.node.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tone.node.withValues(alpha: 0.45)),
            ),
            child: Text(
              line,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.primary),
            ),
          ),
          const SizedBox(height: 14),
          _StartButton(
            label: mastered ? '复习这一章' : '开始闯关',
            fill: tone.node,
            shadow: tone.nodeShadow,
            onTap: onStart,
          ),
        ],
      ),
    );
  }
}

class _StartButton extends StatefulWidget {
  final String label;
  final Color fill;
  final Color shadow;
  final VoidCallback onTap;

  const _StartButton({
    required this.label,
    required this.fill,
    required this.shadow,
    required this.onTap,
  });

  @override
  State<_StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<_StartButton> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    const depth = 5.0;
    final sink = _pressed ? depth : 0.0;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: depth),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            transform: Matrix4.translationValues(0, sink, 0),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: widget.fill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: widget.shadow, width: 2),
              boxShadow: [
                BoxShadow(
                  color: widget.shadow,
                  offset: Offset(0, depth - sink),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.bolt, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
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

String _stageLabel(ChapterStage stage) {
  return switch (stage.id) {
    'symbols' => '阶段一',
    'casting' => '阶段二',
    'reading' => '阶段三',
    _ => stage.pill,
  };
}

_MapTone _toneFor(Chapter chapter) {
  final index = Chapters.all.indexWhere((item) => item.id == chapter.id);
  return _chapterTones[index.clamp(0, _chapterTones.length - 1)];
}

class _MapTone {
  final Color wash;
  final Color banner;
  final Color onBanner;
  final Color node;
  final Color nodeShadow;

  const _MapTone({
    required this.wash,
    required this.banner,
    required this.onBanner,
    required this.node,
    required this.nodeShadow,
  });
}

/// 十三章各有一色：同阶段相邻，跨阶段跳开。
const _chapterTones = [
  _MapTone(
    wash: Color(0xFFE7F6EA),
    banner: Color(0xFF58CC02),
    onBanner: Colors.white,
    node: Color(0xFF58CC02),
    nodeShadow: Color(0xFF3D8C00),
  ),
  _MapTone(
    wash: Color(0xFFE4F4F2),
    banner: Color(0xFF1CB0A6),
    onBanner: Colors.white,
    node: Color(0xFF1CB0A6),
    nodeShadow: Color(0xFF147A73),
  ),
  _MapTone(
    wash: Color(0xFFE8F3E4),
    banner: Color(0xFF7AC70C),
    onBanner: Colors.white,
    node: Color(0xFF7AC70C),
    nodeShadow: Color(0xFF538605),
  ),
  _MapTone(
    wash: Color(0xFFE3F1EC),
    banner: Color(0xFF2E8B6E),
    onBanner: Colors.white,
    node: Color(0xFF2E8B6E),
    nodeShadow: Color(0xFF1E5E4A),
  ),
  _MapTone(
    wash: Color(0xFFE6F0E8),
    banner: Color(0xFF4B7A4E),
    onBanner: Colors.white,
    node: Color(0xFF4B7A4E),
    nodeShadow: Color(0xFF335536),
  ),
  _MapTone(
    wash: Color(0xFFFFF4DC),
    banner: Color(0xFFFFC200),
    onBanner: Color(0xFF5C3A00),
    node: Color(0xFFFFC200),
    nodeShadow: Color(0xFFD98200),
  ),
  _MapTone(
    wash: Color(0xFFFFF0E0),
    banner: Color(0xFFFF9600),
    onBanner: Colors.white,
    node: Color(0xFFFF9600),
    nodeShadow: Color(0xFFA85400),
  ),
  _MapTone(
    wash: Color(0xFFFFECE6),
    banner: Color(0xFFFA7315),
    onBanner: Colors.white,
    node: Color(0xFFFA7315),
    nodeShadow: Color(0xFFB04E08),
  ),
  _MapTone(
    wash: Color(0xFFFBEAF3),
    banner: Color(0xFFCE82FF),
    onBanner: Colors.white,
    node: Color(0xFFCE82FF),
    nodeShadow: Color(0xFF9B4FD4),
  ),
  _MapTone(
    wash: Color(0xFFE8EEFB),
    banner: Color(0xFF1CB0F6),
    onBanner: Colors.white,
    node: Color(0xFF1CB0F6),
    nodeShadow: Color(0xFF0E78B0),
  ),
  _MapTone(
    wash: Color(0xFFE6F2FB),
    banner: Color(0xFF2B70C9),
    onBanner: Colors.white,
    node: Color(0xFF2B70C9),
    nodeShadow: Color(0xFF1B4C8A),
  ),
  _MapTone(
    wash: Color(0xFFFBEDE4),
    banner: Color(0xFFC45C26),
    onBanner: Colors.white,
    node: Color(0xFFC45C26),
    nodeShadow: Color(0xFF8A3B14),
  ),
  _MapTone(
    wash: Color(0xFFF4E8F6),
    banner: Color(0xFF7B4B94),
    onBanner: Colors.white,
    node: Color(0xFF7B4B94),
    nodeShadow: Color(0xFF542F66),
  ),
];
