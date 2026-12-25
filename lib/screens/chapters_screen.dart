import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/chapters.dart';
import '../data/lesson_path.dart';
import '../services/learning_analytics.dart';
import '../services/review_planner.dart';
import '../services/sfx_service.dart';
import '../services/storage_service.dart';
import '../services/study_ledger.dart';
import '../services/study_widget.dart';
import '../services/sync/sync_engine.dart';
import '../services/widget_guide.dart';
import '../theme/app_theme.dart';
import '../widgets/coinny.dart';
import '../widgets/copper_coin.dart';
import '../widgets/streak_sheet.dart';
import '../widgets/tactile.dart';
import '../widgets/analytics_consent_dialog.dart';
import '../widgets/welcome_back_sheet.dart';
import '../widgets/widget_guide_sheet.dart';
import 'chapter_detail_screen.dart';
import 'lesson_flow.dart';
import 'mine_screen.dart';
import 'review_flow.dart';

/// 课程地图：一条连续路径，单元横幅分段，节点是一课。
class ChaptersScreen extends StatefulWidget {
  const ChaptersScreen({super.key});

  @override
  State<ChaptersScreen> createState() => _ChaptersScreenState();
}

class _ChaptersScreenState extends State<ChaptersScreen>
    with SingleTickerProviderStateMixin {
  final _scrollController = ScrollController();
  final _viewportKey = GlobalKey();
  final _lessonKeys = {
    for (final lesson in LessonPath.lessons) lesson.id: GlobalKey(),
  };
  final _unitKeys = {for (final unit in LessonPath.units) unit.id: GlobalKey()};
  late final AnimationController _handoffController;

  Set<String> _completed = {};
  ReviewPlan _reviewPlan = const ReviewPlan(
    allDueKeys: [],
    dueBatchKeys: [],
    warmupKeys: [],
    practiceKeys: [],
  );
  LedgerSnapshot _ledger = const LedgerSnapshot(
    coins: 0,
    freezes: 0,
    days: {},
    currentStreak: 0,
    longestStreak: 0,
    studiedToday: false,
    repairOffer: null,
  );
  bool _loading = true;
  bool _busy = false;
  String? _selectedId;
  String? _focusedUnitId;
  String? _handoffFromId;
  String? _handoffToId;
  var _handoffLandSoundPlayed = false;
  var _didScrollToCurrent = false;
  var _checkedStartupPrompts = false;
  var _widgetGuideBusy = false;
  var _userScrolling = false;
  _Jump? _jump;

  @override
  void initState() {
    super.initState();
    _handoffController =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 900),
          )
          ..addListener(_onHandoffTick)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() {
                _handoffFromId = null;
                _handoffToId = null;
              });
            }
          });
    SyncEngine.dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _handoffController.dispose();
    SyncEngine.dataVersion.removeListener(_load);
    _scrollController.dispose();
    super.dispose();
  }

  void _onHandoffTick() {
    if (!_handoffLandSoundPlayed && _handoffController.value >= 0.56) {
      _handoffLandSoundPlayed = true;
      HapticFeedback.mediumImpact();
      SfxService.instance.playCoin(rate: 1.18, volume: 0.65);
    }
  }

  Future<void> _load({
    bool jumpToCurrent = false,
    String? previousCurrentId,
  }) async {
    final now = DateTime.now();
    final cards = await StorageService.loadCards();
    final completed = await StorageService.loadCompletedLessons();
    final reviewPlan = ReviewPlanner.plan(cards: cards, now: now);
    final ledger = await StudyLedger.load(
      now: now,
      settle: true,
      fallbackCards: cards.values,
    );
    unawaited(StudyWidget.publish(ledger, now: now));
    String? lastWelcomeDay;
    final checkPrompts = !_checkedStartupPrompts;
    if (checkPrompts) {
      _checkedStartupPrompts = true;
      lastWelcomeDay = await ReviewPlanner.loadWelcomeShownDay();
    }
    if (!mounted) return;
    final current = LessonPath.current(completed);
    final shouldHandoff =
        previousCurrentId != null &&
        current != null &&
        current.id != previousCurrentId &&
        completed.contains(previousCurrentId) &&
        Coinny.shouldAnimate(context);
    setState(() {
      _completed = completed;
      _reviewPlan = reviewPlan;
      _ledger = ledger;
      _loading = false;
      if (jumpToCurrent || _selectedId == null) {
        _selectedId = current?.id ?? LessonPath.lessons.last.id;
      }
      final selected = LessonPath.byId(_selectedId!)!;
      if (jumpToCurrent || _focusedUnitId == null) {
        _focusedUnitId = selected.unitId;
      }
      if (shouldHandoff) {
        _handoffFromId = previousCurrentId;
        _handoffToId = current.id;
        _handoffLandSoundPlayed = false;
      }
    });
    if (!_didScrollToCurrent || jumpToCurrent) {
      _didScrollToCurrent = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollTo(_selectedId),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateJump();
      if (shouldHandoff) {
        _handoffController.forward(from: 0);
      }
      unawaited(() async {
        if (checkPrompts) {
          await _handleStartupPrompts(
            now: now,
            ledger: ledger,
            reviewPlan: reviewPlan,
            lastWelcomeDay: lastWelcomeDay,
          );
        }
        if (mounted) {
          await _maybeShowWidgetGuide(
            now: now,
            completed: completed,
            streak: ledger.currentStreak,
          );
        }
      }());
    });
  }

  Future<void> _maybeShowWidgetGuide({
    required DateTime now,
    required Set<String> completed,
    required int streak,
  }) async {
    if (_widgetGuideBusy || !mounted) return;
    _widgetGuideBusy = true;
    try {
      final show = await WidgetGuide.shouldAutoShow(
        completed: completed,
        streak: streak,
        now: now,
      );
      if (!show || !mounted) return;
      await WidgetGuide.markAutoShown(now: now);
      if (!mounted) return;
      await showWidgetGuideSheet(context);
    } finally {
      _widgetGuideBusy = false;
    }
  }

  Future<void> _handleStartupPrompts({
    required DateTime now,
    required LedgerSnapshot ledger,
    required ReviewPlan reviewPlan,
    required String? lastWelcomeDay,
  }) async {
    if (!mounted) return;
    if (await LearningAnalytics.instance.shouldShowConsentPrompt()) {
      if (!mounted) return;
      await showAnalyticsConsentDialog(context);
    }
    if (!mounted) return;
    if (ledger.autoUsedFreezes > 0) {
      showAppToast(context, '连胜护身符已自动为你护住 ${ledger.autoUsedFreezes} 天连胜');
    }
    if (!ReviewPlanner.shouldShowWelcomeBack(
      ledger: ledger,
      plan: reviewPlan,
      now: now,
      lastShownDay: lastWelcomeDay,
    )) {
      return;
    }
    final lastStudied = StudyLedger.latestStudiedDayBefore(ledger.days, now);
    final today = DateTime(now.year, now.month, now.day);
    final inactiveDays = lastStudied == null
        ? null
        : StudyLedger.calendarDaysBetween(lastStudied, today);
    final startWarmup = await showWelcomeBackSheet(
      context,
      dueCount: reviewPlan.totalDueCount,
      warmupCount: reviewPlan.warmupKeys.length,
      inactiveDays: inactiveDays,
    );
    if (startWarmup && mounted) {
      await _startReview(ReviewSessionKind.warmup);
    }
  }

  void _scrollTo(String? lessonId) {
    if (lessonId == null || !mounted || !_scrollController.hasClients) return;
    final ctx = _lessonKeys[lessonId]?.currentContext;
    if (ctx == null) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.3,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  /// 当前课在滚动视口里看不见时，返回它在上方还是下方；看得见返回 null。
  _Jump? _jumpFor(String lessonId) {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final node = _lessonKeys[lessonId]?.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    if (node is! RenderBox || !node.hasSize) return null;
    final top = viewport.localToGlobal(Offset.zero).dy;
    final bottom = top + viewport.size.height;
    final nodeTop = node.localToGlobal(Offset.zero).dy;
    final nodeBottom = nodeTop + node.size.height;
    // 底部留出浮动按钮的高度：节点被按钮挡住也算看不见。
    if (nodeBottom > top && nodeTop < bottom - 96) return null;
    return nodeTop < top ? _Jump.up : _Jump.down;
  }

  void _updateJump() {
    final current = LessonPath.current(_completed);
    final next = current == null ? null : _jumpFor(current.id);
    if (next != _jump) setState(() => _jump = next);
  }

  void _jumpToCurrent() {
    final current = LessonPath.current(_completed);
    final ctx = current == null
        ? null
        : _lessonKeys[current.id]?.currentContext;
    if (ctx == null) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _start(Lesson lesson) async {
    final prevCurrentId = LessonPath.current(_completed)?.id;
    await startLesson(context, lesson);
    if (mounted) {
      await _load(jumpToCurrent: true, previousCurrentId: prevCurrentId);
    }
  }

  Future<void> _startReview(ReviewSessionKind kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await startReviewSession(context, kind: kind);
      if (mounted) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openStreak() async {
    HapticFeedback.selectionClick();
    await showStreakSheet(context, initial: _ledger);
    if (mounted) await _load();
  }

  Future<void> _openMine() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const MineScreen()));
    if (mounted) await _load();
  }

  /// 开发调试开关：仅在 Debug 模式下解锁全部关卡，方便查看和修改各章节内容。
  /// 恢复锁关逻辑时将此值改为 `false` 即可。
  static const bool _devUnlockAll = kDebugMode;

  bool _isUnlocked(Lesson lesson) =>
      _devUnlockAll || LessonPath.isUnlocked(lesson, _completed);

  void _tapNode(Lesson lesson) {
    if (!_isUnlocked(lesson)) {
      HapticFeedback.lightImpact();
      showAppToast(context, '先完成前面的课');
      return;
    }
    if (_selectedId == lesson.id) {
      _start(lesson);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _selectedId = lesson.id;
      _focusedUnitId = lesson.unitId;
    });
  }

  Future<void> _openHandbook(LessonUnit unit) async {
    final chapters = unit.chapters;
    Chapter? chapter = chapters.length == 1 ? chapters.single : null;
    chapter ??= await showModalBottomSheet<Chapter>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in chapters)
              ListTile(
                leading: const Icon(Icons.menu_book),
                title: Text(item.title),
                subtitle: Text(
                  item.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(context).pop(item),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chapter == null || !mounted) return;
    final picked = chapter;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChapterDetailScreen(chapter: picked),
      ),
    );
    if (mounted) await _load();
  }

  void _jumpToStage(ChapterStage stage) {
    final units = LessonPath.unitsOfStage(stage.id);
    final lessons = [for (final unit in units) ...unit.lessons];
    final current = LessonPath.current(_completed);
    final target = lessons.contains(current)
        ? current!
        : lessons.firstWhere(
            (lesson) => !_completed.contains(lesson.id),
            orElse: () => lessons.first,
          );
    if (_isUnlocked(target)) {
      setState(() {
        _selectedId = target.id;
        _focusedUnitId = target.unitId;
      });
    }
    _scrollTo(target.id);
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
    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _updateJump();
    }
    return false;
  }

  void _syncFocus({required bool haptic}) {
    final next = _unitAtFocus();
    if (next == null || next == _focusedUnitId) return;
    final previous = LessonPath.unitById(_focusedUnitId ?? '');
    final crossedStage =
        previous?.stage.id != LessonPath.unitById(next)!.stage.id;
    setState(() {
      _focusedUnitId = next;
    });
    if (!haptic) return;
    if (crossedStage) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  /// 视口顶部往下一点的位置落在哪个单元：取最后一个已经滚过这条线的单元分隔。
  String? _unitAtFocus() {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    final focusY = viewport.localToGlobal(Offset.zero).dy + 96;
    String? current;
    for (final unit in LessonPath.units) {
      final ctx = _unitKeys[unit.id]?.currentContext;
      if (ctx == null) continue;
      final node = ctx.findRenderObject();
      if (node is! RenderBox || !node.hasSize) continue;
      if (node.localToGlobal(Offset.zero).dy <= focusY) {
        current = unit.id;
      }
    }
    return current ?? LessonPath.units.first.id;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SafeArea(bottom: false, child: SizedBox.expand());
    }
    final focused =
        LessonPath.unitById(_focusedUnitId ?? '') ?? LessonPath.units.first;
    final tone = _toneFor(focused);
    final current = LessonPath.current(_completed);
    return Stack(
      fit: StackFit.expand,
      children: [
        // 网点纸跟着滚动一起移动，像在滑一张真的纸。
        CustomPaint(painter: _PaperPainter(_scrollController)),
        Column(
          children: [
            // 和官网一样，顶部（含状态栏）是不带网点的纯色底，单元条连阴影都在这块里。
            ColoredBox(
              color: AppColors.page,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _MapHeader(
                      ledger: _ledger,
                      reviewPlan: _reviewPlan,
                      tone: tone,
                      onOpenStreak: _openStreak,
                      onReviewDue: _busy
                          ? null
                          : () => _startReview(ReviewSessionKind.due),
                      onPractice: _busy
                          ? null
                          : () => _startReview(ReviewSessionKind.practice),
                      onOpenMine: _openMine,
                    ),
                    _UnitBar(
                      unit: focused,
                      completed: _completed,
                      tone: tone,
                      onHandbook: () => _openHandbook(focused),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: SingleChildScrollView(
                      key: _viewportKey,
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      child: AnimatedBuilder(
                        animation: _handoffController,
                        builder: (context, _) {
                          final handoffActive =
                              _handoffFromId != null &&
                              _handoffToId != null &&
                              _handoffController.isAnimating;
                          final handoffT = handoffActive
                              ? _handoffController.value
                              : 1.0;
                          var stopIndex = 0;
                          return Column(
                            children: [
                              for (final stage in ChapterStages.all) ...[
                                if (stage != ChapterStages.all.first)
                                  const SizedBox(height: 8),
                                if (_showStageBanner) ...[
                                  _StageBanner(
                                    stage: stage,
                                    completed: _completed,
                                    current: current,
                                    tone: _toneFor(
                                      LessonPath.unitsOfStage(stage.id).first,
                                    ),
                                    onAction: () => _jumpToStage(stage),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                for (final unit in LessonPath.unitsOfStage(
                                  stage.id,
                                )) ...[
                                  _UnitDivider(
                                    key: _unitKeys[unit.id],
                                    unit: unit,
                                    completed: _completed,
                                    tone: _toneFor(unit),
                                  ),
                                  for (final lesson in unit.lessons)
                                    _PathStop(
                                      lesson: lesson,
                                      unit: unit,
                                      status: _statusOf(lesson, current),
                                      unitProgress:
                                          unit.completedCount(_completed) /
                                          unit.lessons.length,
                                      pathIndex: stopIndex++,
                                      selected: lesson.id == _selectedId,
                                      tone: _toneFor(unit),
                                      nodeKey: _lessonKeys[lesson.id],
                                      handoffRole: !handoffActive
                                          ? _HandoffRole.none
                                          : lesson.id == _handoffFromId
                                          ? _HandoffRole.fromCompleted
                                          : lesson.id == _handoffToId
                                          ? _HandoffRole.toCurrent
                                          : _HandoffRole.none,
                                      handoffProgress: handoffT,
                                      onTap: () => _tapNode(lesson),
                                      onStart: () => _start(lesson),
                                    ),
                                ],
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  if (_handoffFromId != null && _handoffToId != null)
                    IgnorePointer(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([
                          _handoffController,
                          _scrollController,
                        ]),
                        builder: (context, _) {
                          if (!_handoffController.isAnimating) {
                            return const SizedBox.shrink();
                          }
                          final from = _nodeCenterInViewport(_handoffFromId!);
                          final to = _nodeCenterInViewport(_handoffToId!);
                          if (from == null || to == null) {
                            return const SizedBox.shrink();
                          }
                          final targetLesson = LessonPath.byId(_handoffToId!);
                          final targetTone = targetLesson == null
                              ? tone
                              : _toneFor(LessonPath.unitOf(targetLesson));
                          return CustomPaint(
                            painter: _NodeHandoffPainter(
                              from: from,
                              to: to,
                              progress: _handoffController.value,
                              color: targetTone.node,
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (_jump != null)
          Positioned(
            right: 16,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
            child: _JumpButton(up: _jump == _Jump.up, onTap: _jumpToCurrent),
          ),
      ],
    );
  }

  /// 某个课节点中心点相对滚动视口左上角的坐标，用于绘制通关后圆环转移特效。
  Offset? _nodeCenterInViewport(String lessonId) {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final node = _lessonKeys[lessonId]?.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    if (node is! RenderBox || !node.hasSize) return null;
    final globalCenter = node.localToGlobal(
      Offset(node.size.width / 2, node.size.height - 44),
    );
    return viewport.globalToLocal(globalCenter);
  }

  _NodeStatus _statusOf(Lesson lesson, Lesson? current) {
    if (_completed.contains(lesson.id)) return _NodeStatus.completed;
    if (lesson.id == current?.id) return _NodeStatus.current;
    return _NodeStatus.locked;
  }
}

class _MapHeader extends StatelessWidget {
  final LedgerSnapshot ledger;
  final ReviewPlan reviewPlan;
  final _MapTone tone;
  final VoidCallback onOpenStreak;
  final VoidCallback? onReviewDue;
  final VoidCallback? onPractice;
  final VoidCallback onOpenMine;

  const _MapHeader({
    required this.ledger,
    required this.reviewPlan,
    required this.tone,
    required this.onOpenStreak,
    required this.onReviewDue,
    required this.onPractice,
    required this.onOpenMine,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final streak = ledger.currentStreak;
    final canRepair = ledger.repairOffer != null && streak == 0;
    final dueCount = reviewPlan.totalDueCount;
    final dueLabel = dueCount > ReviewPlanner.dueBatchSize
        ? '复习 ${ReviewPlanner.dueBatchSize}+'
        : '复习 $dueCount';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 10, 2),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: canRepair
                ? '连胜可补救'
                : (streak > 0 ? '连续学习 $streak 天' : '开始连胜'),
            child: InkWell(
              onTap: onOpenStreak,
              borderRadius: BorderRadius.circular(20),
              child: _StatChip(
                icon: Icons.local_fire_department,
                iconColor: canRepair
                    ? AppColors.mapOrange
                    : (streak > 0 ? tone.node : scheme.outline),
                label: canRepair ? '可补连胜' : (streak > 0 ? '$streak 天' : '开始连胜'),
                highlighted: canRepair,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: '铜钱 ${ledger.coins}',
            child: InkWell(
              onTap: onOpenStreak,
              borderRadius: BorderRadius.circular(20),
              child: _StatChip(
                leading: const CopperCoinIcon(size: 16),
                label: '${ledger.coins}',
              ),
            ),
          ),
          const Spacer(),
          if (dueCount > 0) ...[
            Semantics(
              button: true,
              label: '复习 $dueCount 条',
              child: InkWell(
                onTap: onReviewDue,
                borderRadius: BorderRadius.circular(20),
                child: _StatChip(
                  icon: Icons.history,
                  iconColor: tone.node,
                  label: dueLabel,
                  highlighted: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ] else if (reviewPlan.canPractice) ...[
            Semantics(
              button: true,
              label: '巩固练习',
              child: InkWell(
                onTap: onPractice,
                borderRadius: BorderRadius.circular(20),
                child: _StatChip(
                  icon: Icons.fitness_center,
                  iconColor: scheme.outline,
                  label: '练习',
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          RoundIconButton(
            icon: Icons.person_outline,
            tooltip: '我的',
            onPressed: onOpenMine,
          ),
        ],
      ),
    );
  }
}

class _UnitBar extends StatelessWidget {
  final LessonUnit unit;
  final Set<String> completed;
  final _MapTone tone;
  final VoidCallback onHandbook;

  const _UnitBar({
    required this.unit,
    required this.completed,
    required this.tone,
    required this.onHandbook,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final stage = unit.stage;
    final done = unit.completedCount(completed);
    final finished = done == unit.lessons.length;
    return Padding(
      // 底部留出阴影的 4 点，节点从阴影下面开始，不会卡进阴影里。
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tone.banner,
          borderRadius: BorderRadius.circular(16),
          // 和阶段牌子（_StageBanner / TactileCard）一样的 2px 描边。
          border: Border.all(color: tone.nodeShadow, width: 2),
          boxShadow: [
            BoxShadow(color: tone.nodeShadow, offset: const Offset(0, 4)),
          ],
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${stage.title} · 第 ${LessonPath.unitNumberInStage(unit)} 单元',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: tone.onBanner.withValues(
                                      alpha: 0.85,
                                    ),
                                    letterSpacing: 0.6,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              unit.title,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(color: tone.onBanner),
                            ),
                          ],
                        ),
                      ),
                      if (finished)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.check_circle,
                            color: tone.onBanner,
                            size: 18,
                          ),
                        ),
                      Text(
                        '$done/${unit.lessons.length}',
                        style: Theme.of(
                          context,
                        ).textTheme.labelMedium?.copyWith(color: tone.onBanner),
                      ),
                    ],
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: '单元手册',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onHandbook,
                    child: Container(
                      width: 64,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: Color(0x1A000000), width: 2),
                        ),
                      ),
                      child: CustomPaint(
                        size: const Size(24, 24),
                        painter: _NotebookIconPainter(tone.onBanner),
                      ),
                    ),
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

/// 线稿本子，和网页章节横幅右侧的图标同一构图：圆角封面、三行字、左边装订线。
class _NotebookIconPainter extends CustomPainter {
  final Color color;

  const _NotebookIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4 * s, 2 * s, 16 * s, 20 * s),
        Radius.circular(3 * s),
      ),
      paint,
    );
    for (final (x1, y1, x2, y2) in const [
      (9.0, 7.0, 16.0, 7.0),
      (9.0, 12.0, 16.0, 12.0),
      (9.0, 17.0, 13.0, 17.0),
      (2.0, 7.0, 5.0, 7.0),
      (2.0, 12.0, 5.0, 12.0),
      (2.0, 17.0, 5.0, 17.0),
    ]) {
      canvas.drawLine(Offset(x1 * s, y1 * s), Offset(x2 * s, y2 * s), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _NotebookIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _StatChip extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final String label;
  final bool highlighted;

  const _StatChip({
    this.icon,
    this.iconColor,
    this.leading,
    required this.label,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: highlighted
            ? AppColors.learningBg
            : scheme.surfaceContainerLowest,
        shape: StadiumBorder(
          side: BorderSide(
            color: highlighted
                ? AppColors.border.withValues(alpha: 0.75)
                : scheme.outlineVariant.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        shadows: const [
          BoxShadow(color: AppColors.unseenBar, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 4),
          ] else if (icon != null) ...[
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 4),
          ],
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

/// 阶段大牌子（图一那种）暂时隐藏，阶段信息只留在吸顶的 _UnitBar 上。
/// 需要时把它设回 true 就能恢复滚动区里的 _StageBanner。
final bool _showStageBanner = false;

class _StageBanner extends StatelessWidget {
  final ChapterStage stage;
  final Set<String> completed;
  final Lesson? current;
  final _MapTone tone;
  final VoidCallback onAction;

  const _StageBanner({
    required this.stage,
    required this.completed,
    required this.current,
    required this.tone,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final units = LessonPath.unitsOfStage(stage.id);
    final finishedUnits = units
        .where((unit) => unit.isCompleted(completed))
        .length;
    final mood = finishedUnits == units.length
        ? _StageMood.finished
        : units.any(
            (unit) =>
                unit.completedCount(completed) > 0 ||
                unit.lessons.contains(current),
          )
        ? _StageMood.active
        : _StageMood.pending;
    final (
      Color fill,
      Color border,
      Color shadow,
      String badge,
      IconData badgeIcon,
      String action,
    ) = switch (mood) {
      _StageMood.finished => (
        Color.alphaBlend(tone.banner.withValues(alpha: 0.35), AppColors.card),
        tone.nodeShadow,
        tone.nodeShadow,
        '已学完',
        Icons.check_circle,
        '回顾',
      ),
      _StageMood.active => (
        tone.banner,
        tone.nodeShadow,
        tone.nodeShadow,
        '进行中',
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
                  '${units.length} 个单元 · 已学完 $finishedUnits',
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
                  color: mood == _StageMood.finished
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

/// 单元之间的分隔线，写着单元序号和名字。
class _UnitDivider extends StatelessWidget {
  final LessonUnit unit;
  final Set<String> completed;
  final _MapTone tone;

  const _UnitDivider({
    super.key,
    required this.unit,
    required this.completed,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final finished = unit.isCompleted(completed);
    final line = Expanded(
      child: Container(height: 2, color: tone.node.withValues(alpha: 0.35)),
    );
    return Padding(
      // 空隙留在分隔线上方，和上一单元的节点隔开。线下面不再留白，
      // 这样分隔线滚进单元条后面时，节点会贴着单元条，和多邻国一样。
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
      child: Row(
        children: [
          line,
          const SizedBox(width: 10),
          if (finished) ...[
            Icon(Icons.check_circle, size: 16, color: tone.nodeShadow),
            const SizedBox(width: 4),
          ],
          Text(
            '第 ${LessonPath.unitNumberInStage(unit)} 单元 · ${unit.title}',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: finished ? tone.nodeShadow : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          line,
        ],
      ),
    );
  }
}

enum _HandoffRole { none, fromCompleted, toCurrent }

class _PathStop extends StatelessWidget {
  final Lesson lesson;
  final LessonUnit unit;
  final _NodeStatus status;
  final double unitProgress;
  final int pathIndex;
  final bool selected;
  final _MapTone tone;
  final Key? nodeKey;
  final _HandoffRole handoffRole;
  final double handoffProgress;
  final VoidCallback onTap;
  final VoidCallback onStart;

  const _PathStop({
    required this.lesson,
    required this.unit,
    required this.status,
    required this.unitProgress,
    required this.pathIndex,
    required this.selected,
    required this.tone,
    this.nodeKey,
    this.handoffRole = _HandoffRole.none,
    this.handoffProgress = 1.0,
    required this.onTap,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    const pattern = [0.0, -1.0, -1.4, -1.0, 0.0, 1.0, 1.4, 1.0];
    final shift = pattern[pathIndex % pattern.length];
    final alignX = shift * 0.42;
    final arriveT = handoffRole == _HandoffRole.toCurrent
        ? Curves.easeOutBack
              .transform(((handoffProgress - 0.50) / 0.42).clamp(0.0, 1.0))
              .clamp(0.0, 1.2)
        : 1.0;
    final arriveOpacity = handoffRole == _HandoffRole.toCurrent
        ? ((handoffProgress - 0.48) / 0.25).clamp(0.0, 1.0)
        : 1.0;
    final node = Align(
      alignment: Alignment(alignX, 0),
      child: KeyedSubtree(
        key: nodeKey,
        child: _Node(
          lesson: lesson,
          status: status,
          unitProgress: unitProgress,
          selected: selected,
          tone: tone,
          handoffRole: handoffRole,
          handoffProgress: handoffProgress,
          onTap: onTap,
        ),
      ),
    );
    // Coinny 站在当前课节点旁、路径的另一侧；站右侧时镜像，让举起的手朝向路径。
    final coinnyOnLeft = shift >= 0;
    return Padding(
      padding: EdgeInsets.only(bottom: selected ? 12 : 20),
      child: Column(
        children: [
          if (status == _NodeStatus.current)
            LayoutBuilder(
              builder: (context, constraints) {
                // 画板四周约有 13% 留白，120 的画布里角色本体和 96 的进度环差不多高。
                const coinnySize = 120.0;
                const ringSize = 96.0;
                final width = constraints.maxWidth;
                final nodeCenter = width / 2 + alignX * (width - ringSize) / 2;
                final left = coinnyOnLeft
                    ? nodeCenter - ringSize / 2 - coinnySize
                    : nodeCenter + ringSize / 2;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    node,
                    Positioned(
                      left: left,
                      // 和进度环的中心对齐：进度环贴着这一列的底边。
                      bottom: ringSize / 2 - coinnySize / 2,
                      child: Opacity(
                        opacity: arriveOpacity,
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - arriveOpacity) * 14),
                          child: Transform.scale(
                            scale: handoffRole == _HandoffRole.toCurrent
                                ? (0.72 + 0.28 * arriveT)
                                : 1.0,
                            child: Coinny(
                              size: coinnySize,
                              mood: CoinnyMood.greet,
                              flipped: !coinnyOnLeft,
                              semanticLabel: 'Coinny 在当前课旁边挥手',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            )
          else
            node,
          if (selected) ...[
            const SizedBox(height: 12),
            Opacity(
              opacity: arriveOpacity,
              child: Transform.translate(
                offset: Offset(0, (1.0 - arriveOpacity) * 16),
                child: _LessonCard(
                  lesson: lesson,
                  unit: unit,
                  status: status,
                  tone: tone,
                  onStart: onStart,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Node extends StatelessWidget {
  final Lesson lesson;
  final _NodeStatus status;
  final double unitProgress;
  final bool selected;
  final _MapTone tone;
  final _HandoffRole handoffRole;
  final double handoffProgress;
  final VoidCallback onTap;

  const _Node({
    required this.lesson,
    required this.status,
    required this.unitProgress,
    required this.selected,
    required this.tone,
    this.handoffRole = _HandoffRole.none,
    this.handoffProgress = 1.0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = status == _NodeStatus.current;
    final (
      Color fill,
      Color border,
      Color shadow,
      Color iconColor,
      IconData icon,
      double size,
      double depth,
    ) = switch (status) {
      _NodeStatus.completed => (
        tone.node,
        selected ? Colors.white : tone.nodeShadow,
        tone.nodeShadow,
        tone.onBanner,
        lesson.isTest ? Icons.emoji_events_rounded : Icons.check_rounded,
        64.0,
        5.0,
      ),
      _NodeStatus.current => (
        tone.node,
        Colors.white,
        tone.nodeShadow,
        tone.onBanner,
        lesson.isTest ? Icons.emoji_events_rounded : Icons.play_arrow_rounded,
        72.0,
        7.0,
      ),
      _NodeStatus.locked => (
        scheme.surfaceContainerHigh,
        scheme.outlineVariant,
        AppColors.unseenBar,
        scheme.outline,
        lesson.isTest ? Icons.emoji_events_outlined : Icons.lock_rounded,
        64.0,
        4.0,
      ),
    };
    final isToCurrent = handoffRole == _HandoffRole.toCurrent;
    final isFromCompleted = handoffRole == _HandoffRole.fromCompleted;
    final landT = isToCurrent
        ? ((handoffProgress - 0.50) / 0.45).clamp(0.0, 1.0)
        : 1.0;
    final bubbleOpacity = isToCurrent
        ? Curves.easeOut.transform(
            ((handoffProgress - 0.52) / 0.28).clamp(0.0, 1.0),
          )
        : 1.0;
    final nodeScale = isToCurrent
        ? (0.86 + 0.14 * Curves.easeOutBack.transform(landT))
        : isFromCompleted
        ? (1.0 +
              0.10 *
                  math.sin((handoffProgress / 0.42).clamp(0.0, 1.0) * math.pi))
        : 1.0;
    final effectiveRingProgress = isToCurrent
        ? unitProgress * Curves.easeOutCubic.transform(landT)
        : unitProgress;
    return Column(
      children: [
        if (current)
          Opacity(
            opacity: bubbleOpacity,
            child: Transform.translate(
              offset: Offset(0, (1.0 - bubbleOpacity) * 10),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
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
            ),
          ),
        Semantics(
          button: true,
          selected: selected,
          label: lesson.title,
          child: Transform.scale(
            scale: nodeScale,
            child: _RingNode(
              progress: effectiveRingProgress,
              showRing: current,
              color: tone.node,
              child: _RoundMapButton(
                size: size,
                fill: fill,
                border: border,
                shadow: shadow,
                borderWidth: current || selected ? 4 : 2,
                depth: depth,
                onTap: onTap,
                child: Icon(icon, size: current ? 36 : 30, color: iconColor),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 完课回到地图后：旧节点绽放完成涟漪，高亮光环沿弧线滑落到新当前课并激起解锁光圈。
class _NodeHandoffPainter extends CustomPainter {
  final Offset from;
  final Offset to;
  final double progress;
  final Color color;

  const _NodeHandoffPainter({
    required this.from,
    required this.to,
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. 旧节点完成盖章涟漪（0.0 ~ 0.46）。
    if (progress < 0.46) {
      final t = (progress / 0.46).clamp(0.0, 1.0);
      final alpha = (1.0 - t).clamp(0.0, 1.0);
      final r = 34 + 34 * Curves.easeOutCubic.transform(t);
      canvas.drawCircle(
        from,
        r,
        Paint()
          ..color = AppColors.cheese.withValues(alpha: 0.75 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0 * alpha + 1.0,
      );
    }

    // 2. 高亮圆环/流光从旧节点飞向新当前课节点（0.10 ~ 0.64）。
    if (progress >= 0.08 && progress <= 0.68) {
      final travelT = Curves.easeInOutCubic.transform(
        ((progress - 0.08) / 0.56).clamp(0.0, 1.0),
      );
      final mid = Offset(
        (from.dx + to.dx) / 2 + (to.dx >= from.dx ? 24 : -24),
        (from.dy + to.dy) / 2,
      );
      final currentPos = _quadBezier(from, mid, to, travelT);
      final fade = travelT > 0.82
          ? (1.0 - (travelT - 0.82) / 0.18).clamp(0.0, 1.0)
          : 1.0;

      // 柔和拖尾光点。
      for (var i = 1; i <= 4; i++) {
        final backT = (travelT - i * 0.055).clamp(0.0, 1.0);
        final p = _quadBezier(from, mid, to, backT);
        final trailAlpha = (0.42 - i * 0.09).clamp(0.0, 1.0) * fade;
        canvas.drawCircle(
          p,
          14.0 - i * 2.2,
          Paint()..color = AppColors.cheese.withValues(alpha: trailAlpha),
        );
      }

      // 转移中的高亮光环（从旧节点的进度环大小缩聚成能量环，落地前再展开）。
      final ringRadius = 22.0 + 18.0 * math.sin(travelT * math.pi);
      canvas.drawCircle(
        currentPos,
        ringRadius,
        Paint()
          ..color = color.withValues(alpha: 0.25 * fade)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        currentPos,
        ringRadius,
        Paint()
          ..color = AppColors.cheese.withValues(alpha: 0.92 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5,
      );
    }

    // 3. 落地新节点时绽放解锁光圈（0.54 ~ 1.0）。
    if (progress >= 0.54) {
      final t = ((progress - 0.54) / 0.46).clamp(0.0, 1.0);
      final alpha = (1.0 - t).clamp(0.0, 1.0);
      final r = 42 + 30 * Curves.easeOutCubic.transform(t);
      canvas.drawCircle(
        to,
        r,
        Paint()
          ..color = color.withValues(alpha: 0.55 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0 * alpha + 0.8,
      );
    }
  }

  Offset _quadBezier(Offset p0, Offset p1, Offset p2, double t) {
    final u = 1.0 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _NodeHandoffPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.from != from ||
      oldDelegate.to != to;
}

class _RingNode extends StatefulWidget {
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
  State<_RingNode> createState() => _RingNodeState();
}

class _RingNodeState extends State<_RingNode>
    with SingleTickerProviderStateMixin {
  AnimationController? _breathController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBreathing();
  }

  @override
  void didUpdateWidget(covariant _RingNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showRing != widget.showRing) {
      _syncBreathing();
    }
  }

  void _syncBreathing() {
    final shouldBreathe =
        widget.showRing && Coinny.ambientAnimationsEnabled(context);
    if (shouldBreathe) {
      if (_breathController == null) {
        _breathController = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2000),
        )..repeat(reverse: true);
      } else if (!_breathController!.isAnimating) {
        _breathController!.repeat(reverse: true);
      }
    } else {
      _breathController?.dispose();
      _breathController = null;
    }
  }

  @override
  void dispose() {
    _breathController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showRing) return widget.child;
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    final controller = _breathController;
    if (controller == null) {
      return SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(96, 96),
              painter: _RingPainter(
                progress: widget.progress.clamp(0.08, 1),
                track: track,
                color: widget.color,
                breath: 0,
              ),
            ),
            widget.child,
          ],
        ),
      );
    }

    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final breath = Curves.easeInOutSine.transform(controller.value);
              return Transform.scale(
                scale: 1.0 + 0.04 * breath,
                child: CustomPaint(
                  size: const Size(96, 96),
                  painter: _RingPainter(
                    progress: widget.progress.clamp(0.08, 1),
                    track: track,
                    color: widget.color,
                    breath: breath,
                  ),
                ),
              );
            },
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color color;
  final double breath;

  const _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
    this.breath = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;

    // 柔和外扩呼吸光晕环：随呼吸周期由内向外舒展淡出。
    if (breath > 0.001) {
      final haloRadius = radius + 4.0 + 7.0 * breath;
      final haloAlpha = (0.34 * (1.0 - breath * 0.72)).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        haloRadius,
        Paint()
          ..color = color.withValues(alpha: haloAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5 * (1.0 - breath * 0.45),
      );
    }

    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final fillColor = Color.lerp(color, AppColors.cheese, 0.22 * breath)!;
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 + 1.0 * breath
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
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.breath != breath;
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

/// 点开节点后弹出的卡片：课名、第几课、开始按钮。
class _LessonCard extends StatelessWidget {
  final Lesson lesson;
  final LessonUnit unit;
  final _NodeStatus status;
  final _MapTone tone;
  final VoidCallback onStart;

  const _LessonCard({
    required this.lesson,
    required this.unit,
    required this.status,
    required this.tone,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final number = unit.lessons.indexOf(lesson) + 1;
    final done = status == _NodeStatus.completed;
    final detail = lesson.isTest
        ? '混合考本单元 ${unit.regularLessons.length} 课的内容。'
        : lesson.mnemonic;
    return FoldClearance(
      child: TactileCard(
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
                    label: lesson.isTest
                        ? '单元测验'
                        : '第 $number 课，共 ${unit.lessons.length} 课',
                    icon: lesson.isTest
                        ? Icons.emoji_events_rounded
                        : Icons.local_fire_department,
                    background: tone.node.withValues(alpha: 0.18),
                    foreground: tone.nodeShadow,
                    border: tone.node.withValues(alpha: 0.35),
                  ),
                ),
                if (done) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.check_circle, size: 18, color: tone.nodeShadow),
                  const SizedBox(width: 2),
                  Text('已完成', style: Theme.of(context).textTheme.labelSmall),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              lesson.title,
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
                detail,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.primary),
              ),
            ),
            const SizedBox(height: 14),
            _StartButton(
              label: done ? '再练一次' : '开始',
              fill: tone.node,
              shadow: tone.nodeShadow,
              onTap: onStart,
            ),
          ],
        ),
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

enum _NodeStatus { completed, current, locked }

enum _StageMood { finished, active, pending }

String _stageLabel(ChapterStage stage) {
  return switch (stage.id) {
    'symbols' => '阶段一',
    'casting' => '阶段二',
    'reading' => '阶段三',
    _ => stage.pill,
  };
}

/// 每个单元按五行取色，沿相生顺序循环（木→火→土→金→水），让地图不止绿和橘。
/// 五行色来自设计系统的 WuXingColors（见 app_theme.dart）。
const _elementCycle = ['木', '火', '土', '金', '水'];

_MapTone _toneFor(LessonUnit unit) {
  final index = LessonPath.units.indexWhere((u) => u.id == unit.id);
  final element = _elementCycle[(index < 0 ? 0 : index) % _elementCycle.length];
  return _elementTones[element]!;
}

/// 地图滚动区的网点纸：网点按滚动偏移平移，和内容一起走，像在滑一张真的纸。
/// 网格和颜色与全局 AppBackground 的 _DotPainter 一致，静止时无缝衔接顶栏区域。
enum _Jump { up, down }

/// 当前课滑出屏幕时右下角浮出的「回到当前课程」按钮，箭头指向当前课所在方向。
class _JumpButton extends StatelessWidget {
  final bool up;
  final VoidCallback onTap;

  const _JumpButton({required this.up, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: up ? '回到当前课程（向上）' : '回到当前课程（向下）',
      excludeSemantics: true,
      child: TactileCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        radius: 16,
        depth: 4,
        color: scheme.surfaceContainerLowest,
        borderColor: scheme.outlineVariant,
        shadowColor: scheme.outlineVariant,
        child: SizedBox(
          width: 56,
          height: 56,
          child: Icon(
            up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 26,
            color: scheme.primary,
          ),
        ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  final ScrollController controller;

  _PaperPainter(this.controller) : super(repaint: controller);

  static const _step = 20.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.page);
    final dot = Paint()..color = AppColors.pageDot;
    final offset = controller.hasClients ? controller.offset : 0.0;
    final phase = offset % _step;
    for (
      var y = _step / 2 - phase - _step;
      y < size.height + _step;
      y += _step
    ) {
      for (var x = _step / 2; x < size.width; x += _step) {
        canvas.drawCircle(Offset(x, y), 1.5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_PaperPainter oldDelegate) =>
      oldDelegate.controller != controller;
}

class _MapTone {
  /// 横幅和节点的面色（五行 border）。
  final Color banner;

  /// 压在面色上的深色文字（五行 foreground，对比度 ≥ 6:1）。
  final Color onBanner;

  /// 节点面色，同 banner。
  final Color node;

  /// 立体投影和进度环（五行 foreground）。
  final Color nodeShadow;

  const _MapTone({
    required this.banner,
    required this.onBanner,
    required this.node,
    required this.nodeShadow,
  });
}

/// 五行标签色铺到地图：border 当面色，foreground 当文字和立体投影。
/// 木的标签色是荧光薄荷绿，铺成整条横幅太扎眼，改用阶段一的抹茶。
final _elementTones = <String, _MapTone>{
  for (final entry in WuXingColors.byName.entries)
    entry.key: entry.key == '木'
        ? const _MapTone(
            banner: AppColors.stageSymbols,
            onBanner: AppColors.stageSymbolsInk,
            node: AppColors.stageSymbols,
            nodeShadow: AppColors.stageSymbolsEdge,
          )
        : _MapTone(
            banner: entry.value.border,
            onBanner: entry.value.foreground,
            node: entry.value.border,
            nodeShadow: entry.value.foreground,
          ),
};
