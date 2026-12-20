import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/atlas_tables.dart';
import '../data/chapters.dart';
import '../data/knowledge_catalog.dart';
import '../data/lesson_path.dart';
import '../data/teaching_notes.dart';
import '../models/question.dart';
import '../models/srs_card.dart';
import '../services/sfx_service.dart';
import '../services/srs_scheduler.dart';
import '../services/learning_analytics.dart';
import '../services/storage_service.dart';
import '../services/study_queue.dart';
import '../services/sync/sync_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/coinny.dart';
import '../widgets/flip_card.dart';
import '../widgets/lesson_intro_card.dart';
import '../widgets/tactile.dart';
import '../widgets/teaching_card.dart';
import 'chapter_tables_screen.dart';

/// 第一题之前先看的引入卡。
class SessionIntro {
  final String badge;
  final String title;
  final String subtitle;
  final List<AtlasTable> tables;
  final String mnemonic;

  const SessionIntro({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.tables,
    required this.mnemonic,
  });
}

/// 一次练习的结果。
class SessionResult {
  final int answered;
  final int correct;

  const SessionResult({required this.answered, required this.correct});
}

/// 消费一个题目队列。章节和今日传入排好的知识点，
/// 本次题数在进入时定下，答错不追加；课和测验传入 [loadQueue]，答错会在末尾补题。
class StudySessionScreen extends StatefulWidget {
  final String title;
  final Future<List<String>> Function()? loadItemKeys;
  final Future<StudyQueue> Function()? loadQueue;

  /// 每答完这么多题提示休息。只影响界面，不写进度。
  final int? restEvery;

  final SessionIntro? intro;

  /// 从未评分过的知识点先看教学卡。课里由引入卡代替，不再逐条显示。
  final bool showTeachingCards;

  /// 做完最后一题时调用。返回的页面替换练习页；返回空则弹出默认的结束提示。
  final Future<Widget?> Function(SessionResult result)? onFinished;

  /// 统计用的练习入口。未同意时不会上传。
  final String analyticsMode;
  final String? lessonId;
  final String? chapterId;

  const StudySessionScreen({
    super.key,
    required this.title,
    this.loadItemKeys,
    this.loadQueue,
    this.restEvery,
    this.intro,
    this.showTeachingCards = true,
    this.onFinished,
    this.analyticsMode = 'practice',
    this.lessonId,
    this.chapterId,
  }) : assert((loadItemKeys == null) != (loadQueue == null));

  @override
  State<StudySessionScreen> createState() => _StudySessionScreenState();
}

class _StudySessionScreenState extends State<StudySessionScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final Map<String, SrsCard> _cards = {};
  final Set<String> _missedKeys = {};
  StudyQueue? _queue;
  Question? _question;
  int _answered = 0;
  int _correct = 0;
  int _combo = 0;
  int _progressPulseTick = 0;
  bool _lastCorrect = false;
  bool _loading = true;
  bool _prepared = false;
  bool _showTeaching = false;
  bool _introSeen = false;
  bool _finishing = false;
  String? _error;
  String? _cheerMessage;
  Future<void>? _ready;
  Future<void>? _pendingGrade;
  late final AnimationController _cheerController;

  /// 当前这道题作答前在查表页停留的总时长，评分时从答题用时里扣掉。
  Duration _lookupTime = Duration.zero;
  bool _openedTable = false;
  AnalyticsSession? _analyticsSession;
  var _analyticsEnded = false;
  String? _exitReason;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cheerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_analyticsEnded && _analyticsSession != null) {
      unawaited(_endAnalytics(_exitReason ?? 'back'));
    }
    _cheerController.dispose();
    unawaited(SyncEngine.instance.sync());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(LearningAnalytics.instance.markBackgrounded());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_resumeAnalytics());
    }
  }

  Future<void> _resumeAnalytics() async {
    await LearningAnalytics.instance.resumeFromBackground();
    final open = await LearningAnalytics.instance.openSession();
    if (open == null && _analyticsSession != null && !_analyticsEnded) {
      _analyticsEnded = true;
    }
  }

  bool _shouldAnimate(BuildContext context) => Coinny.shouldAnimate(context);

  bool get _showIntro => widget.intro != null && !_introSeen;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final StudyQueue queue;
      final loadQueue = widget.loadQueue;
      if (loadQueue != null) {
        queue = await loadQueue();
      } else {
        final keys = await widget.loadItemKeys!();
        queue = FixedStudyQueue([
          for (final key in keys)
            if (_questionFor(key) != null) key,
        ]);
      }
      if (!mounted) return;
      setState(() {
        _queue = queue;
        _answered = 0;
        _correct = 0;
        _combo = 0;
        _progressPulseTick = 0;
        _loading = false;
      });
      _schedulePrepare();
      unawaited(_startAnalytics(queue.total));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '题目加载失败：$error';
        _loading = false;
      });
    }
  }

  void _schedulePrepare() {
    final key = _queue?.currentKey;
    if (key == null) return;
    _question = _questionFor(key);
    _prepared = false;
    _showTeaching = false;
    _lookupTime = Duration.zero;
    _openedTable = false;
    _ready = _prepareCurrent(key);
  }

  Future<void> _prepareCurrent(String key) async {
    if (!_cards.containsKey(key)) {
      final existing = await StorageService.loadCard(key);
      if (existing != null) {
        _cards[key] = existing;
      } else {
        final created = SrsScheduler.introduce(key, DateTime.now());
        await StorageService.saveCard(created);
        _cards[key] = created;
      }
    }
    if (!mounted || _queue?.currentKey != key) return;
    final card = _cards[key]!;
    setState(() {
      _prepared = true;
      _showTeaching =
          widget.showTeachingCards &&
          card.reps == 0 &&
          card.lastReviewedAt == null;
    });
    final session = _analyticsSession;
    if (session != null) {
      session.screen = _showIntro
          ? 'intro'
          : (_showTeaching ? 'teaching' : 'question');
      unawaited(LearningAnalytics.instance.updateOpenSession(session));
    }
  }

  Future<void> _grade(bool correct, Duration elapsed) async {
    await _ready;
    final question = _question;
    if (question == null) return;
    final now = DateTime.now();
    final current =
        _cards[question.itemKey] ??
        SrsScheduler.introduce(question.itemKey, now);
    final missedInSession = _missedKeys.contains(question.itemKey);
    final thinking = elapsed - _lookupTime;
    final updated = SrsScheduler.grade(
      card: current,
      correct: correct,
      elapsed: thinking.isNegative ? Duration.zero : thinking,
      now: now,
      missedInSession: missedInSession,
    );
    if (!correct) _missedKeys.add(question.itemKey);
    _lastCorrect = correct;
    if (correct) _correct++;
    _cards[question.itemKey] = updated;
    await StorageService.saveCard(updated);
    await _recordAnalyticsAnswer(question, correct, thinking);
  }

  Future<void> _handleCorrect(Duration elapsed) async {
    await _grade(true, elapsed);
    if (!mounted) return;
    final nextCombo = _combo + 1;
    final animate = _shouldAnimate(context);
    final isMilestone = nextCombo == 5 || nextCombo == 10;
    setState(() {
      _combo = nextCombo;
      if (animate && isMilestone) {
        _cheerMessage = nextCombo == 10 ? '十连对！炉火纯青！' : '五连对！手气正旺！';
      }
    });
    if (animate && isMilestone) {
      _cheerController.forward(from: 0);
    }
    await _advance();
  }

  Future<void> _handleWrong(Duration elapsed) async {
    if (mounted && _combo != 0) {
      setState(() {
        _combo = 0;
      });
    } else {
      _combo = 0;
    }
    await _grade(false, elapsed);
  }

  Future<void> _advance() async {
    final queue = _queue;
    if (queue == null || _finishing) return;
    queue.record(correct: _lastCorrect);
    final answered = _answered + 1;
    final hasMore = queue.currentKey != null;
    final restEvery = widget.restEvery;
    if (restEvery != null &&
        restEvery > 0 &&
        hasMore &&
        answered % restEvery == 0) {
      final keepGoing = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('休息一下'),
          content: Text('已完成 $answered 题。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('暂时退出'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('继续'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (keepGoing != true) {
        _exitReason = 'rest_exit';
        await _endAnalytics('rest_exit');
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }
    }
    if (!mounted) return;
    if (!hasMore) {
      _answered = answered;
      await _finish();
      return;
    }
    setState(() {
      _answered = answered;
      if (_lastCorrect) {
        _progressPulseTick++;
      }
    });
    _schedulePrepare();
  }

  Future<void> _finish() async {
    _finishing = true;
    await _endAnalytics('completed');
    final onFinished = widget.onFinished;
    if (onFinished != null) {
      final page = await onFinished(
        SessionResult(answered: _answered, correct: _correct),
      );
      if (!mounted) return;
      if (page != null) {
        await Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (context) => page));
        return;
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('本次练完了'),
        content: const Text('这批知识点已经过了一遍。'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('返回'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Chapter? get _currentChapter {
    if (_loading || _error != null) return null;
    final question = _question;
    if (question == null || _queue?.currentKey == null) return null;
    return Chapters.forQuestionType(question.questionType);
  }

  /// 压栈打开，不动本页状态，返回时还在原题。
  Future<void> _openTables(Chapter chapter) async {
    final countsTowardAnswer = !_showTeaching && !_showIntro;
    final position = _queue?.position;
    final openedAt = DateTime.now();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChapterTablesScreen(chapter: chapter),
      ),
    );
    if (countsTowardAnswer && position == _queue?.position) {
      _lookupTime += DateTime.now().difference(openedAt);
      _openedTable = true;
    }
  }

  Future<void> _startAnalytics(int plannedCount) async {
    final lesson = widget.lessonId == null
        ? null
        : LessonPath.byId(widget.lessonId!);
    final unit = lesson == null ? null : LessonPath.unitOf(lesson);
    final session = AnalyticsSession(
      sessionId: LearningAnalytics.randomUuid(),
      mode: widget.analyticsMode,
      plannedCount: plannedCount,
      lessonId: widget.lessonId,
      unitId: unit?.id,
      stageId: unit?.stage.id,
      chapterId: widget.chapterId,
      screen: widget.intro != null ? 'intro' : 'question',
    );
    _analyticsSession = session;
    await LearningAnalytics.instance.startSession(session);
  }

  Future<void> _recordAnalyticsAnswer(
    Question question,
    bool correct,
    Duration thinking,
  ) async {
    final session = _analyticsSession;
    final queue = _queue;
    if (session == null || queue == null) return;
    final ms = thinking.isNegative ? 0 : thinking.inMilliseconds;
    session.answered += 1;
    if (correct) session.correct += 1;
    session.position = queue.position + 1;
    session.screen = 'question';
    session.lastItemKey = question.itemKey;
    session.lastQuestionType = question.questionType;
    session.lastCorrect = correct;
    await LearningAnalytics.instance.updateOpenSession(session);
    await LearningAnalytics.instance.recordAnswer(
      session: session,
      questionType: question.questionType,
      itemKey: question.itemKey,
      context: analyticsContext(question.context),
      correct: correct,
      phase: queue.currentPhase,
      position: queue.position + 1,
      thinkingMs: ms,
      openedTable: _openedTable,
    );
  }

  Future<void> _endAnalytics(String reason) async {
    final session = _analyticsSession;
    if (session == null || _analyticsEnded) return;
    _analyticsEnded = true;
    if (_showIntro) {
      session.screen = 'intro';
    } else if (_showTeaching) {
      session.screen = 'teaching';
    } else {
      session.screen = 'question';
    }
    await LearningAnalytics.instance.endSession(
      session: session,
      reason: reason,
      screen: session.screen,
      answered: session.answered,
      correct: session.correct,
      position: session.position,
      lastItemKey: session.lastItemKey,
      lastQuestionType: session.lastQuestionType,
      lastCorrect: session.lastCorrect,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chapter = _currentChapter;
    final scheme = Theme.of(context).colorScheme;
    final queue = _queue;
    final animate = _shouldAnimate(context);
    final showProgress =
        !_loading && _error == null && queue != null && queue.total > 0;
    final position = queue == null
        ? 0
        : (queue.position < queue.total ? queue.position : queue.total - 1);
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailHeader(
                title: widget.title,
                icon: Icons.edit_note,
                trailing: chapter != null
                    ? TactileCard(
                        onTap: () {
                          SfxService.instance.playTap();
                          _openTables(chapter);
                        },
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        radius: 999,
                        depth: 3,
                        color: scheme.surfaceContainerLowest,
                        shadowColor: AppColors.border,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.table_chart_outlined,
                              size: 16,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '查表',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: scheme.primary),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
              if (showProgress)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                  child: _SessionProgressStrip(
                    current: position + 1,
                    total: queue.total,
                    value: _answered / queue.total,
                    combo: _combo,
                    pulseTick: _progressPulseTick,
                    animate: animate,
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: _buildBody()),
                    if (animate && _cheerMessage != null)
                      AnimatedBuilder(
                        animation: _cheerController,
                        builder: (context, _) {
                          final t = _cheerController.value;
                          if (!_cheerController.isAnimating || t >= 1.0) {
                            return const SizedBox.shrink();
                          }
                          return Positioned(
                            top: 6,
                            left: 16,
                            right: 16,
                            child: IgnorePointer(
                              child: Center(
                                child: _ComboCheerBanner(
                                  progress: t,
                                  message: _cheerMessage!,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!),
            const SizedBox(height: 16),
            TactileButton(label: '重试', onPressed: _load),
          ],
        ),
      );
    }
    final queue = _queue;
    final question = _question;
    if (queue == null || queue.total == 0 || question == null) {
      return const Center(child: Text('没有要练习的内容'));
    }
    if (!_prepared) {
      return const Center(child: CircularProgressIndicator());
    }
    final intro = widget.intro;
    if (_showIntro && intro != null) {
      return LessonIntroCard(
        badge: intro.badge,
        title: intro.title,
        subtitle: intro.subtitle,
        tables: intro.tables,
        mnemonic: intro.mnemonic,
        onContinue: () {
          SfxService.instance.playTap();
          setState(() {
            _introSeen = true;
          });
          final session = _analyticsSession;
          if (session != null) {
            session.screen = 'question';
            unawaited(LearningAnalytics.instance.updateOpenSession(session));
          }
        },
      );
    }
    final note = TeachingNotes.forQuestion(question);
    final chapter = Chapters.forQuestionType(question.questionType);
    final teaching = TeachingNotes.forKey(question.itemKey);
    if (_showTeaching && teaching != null) {
      return TeachingCard(
        note: teaching,
        onContinue: () {
          SfxService.instance.playTap();
          setState(() {
            _showTeaching = false;
          });
          final session = _analyticsSession;
          if (session != null) {
            session.screen = 'question';
            unawaited(LearningAnalytics.instance.updateOpenSession(session));
          }
        },
      );
    }
    return SafeArea(
      child: FlipCard(
        key: ValueKey('${queue.position}:${question.itemKey}:${question.text}'),
        question: question,
        combo: _combo,
        wrongHint: note == null ? null : '${note.fact}。${note.hint}',
        onLookup: chapter == null ? null : () => _openTables(chapter),
        onCorrectAnswer: (elapsed) {
          _pendingGrade = _handleCorrect(elapsed);
        },
        onWrongAnswer: (_, elapsed) {
          _pendingGrade = _handleWrong(elapsed);
        },
        onNext: () async {
          await _pendingGrade;
          if (!mounted) return;
          await _advance();
        },
      ),
    );
  }
}

/// 答题页顶部的进度条 + 题号 + 连对徽章组合条，高度固定避免连对出现/消失时下方卡片跳动。
class _SessionProgressStrip extends StatelessWidget {
  final int current;
  final int total;
  final double value;
  final int combo;
  final int pulseTick;
  final bool animate;

  const _SessionProgressStrip({
    required this.current,
    required this.total,
    required this.value,
    required this.combo,
    required this.pulseTick,
    required this.animate,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: 32,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: _SessionProgressBar(
              value: value,
              combo: combo,
              pulseTick: pulseTick,
              animate: animate,
            ),
          ),
          const SizedBox(width: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$current',
                  style: textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: '/$total',
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.outline,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: animate
                ? const Duration(milliseconds: 220)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            alignment: Alignment.centerRight,
            child: combo >= 2
                ? Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _ComboBadge(combo: combo, animate: animate),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// 手绘触感立体进度条：2px 棕褐描边 + 实色底影 + 凹槽轨道 + 3D 高光胶囊填充 + 答对扫光。
class _SessionProgressBar extends StatelessWidget {
  final double value;
  final int combo;
  final int pulseTick;
  final bool animate;

  const _SessionProgressBar({
    required this.value,
    required this.combo,
    required this.pulseTick,
    required this.animate,
  });

  @override
  Widget build(BuildContext context) {
    const barHeight = 18.0;
    const shadowDepth = 2.5;
    final clamped = value.clamp(0.0, 1.0);

    final (Color fillColor, Color rimColor) = switch (combo) {
      >= 5 => (AppColors.mapGold, AppColors.mapOrange),
      >= 3 => (AppColors.cheese, AppColors.stageCastingEdge),
      _ => (AppColors.stageSymbols, AppColors.stageSymbolsEdge),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: shadowDepth),
      child: Container(
        height: barHeight,
        decoration: BoxDecoration(
          color: AppColors.unseenBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.border, width: 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.border.withValues(alpha: 0.24),
              offset: const Offset(0, shadowDepth),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 轨道顶部微凹槽阴影，做出压进纸面的槽感。
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 3,
                child: ColoredBox(
                  color: AppColors.unseenBar.withValues(alpha: 0.45),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth;
                  final innerHeight = constraints.maxHeight;
                  final targetWidth = clamped <= 0
                      ? 0.0
                      : math.min(
                          maxWidth,
                          math.max(innerHeight, maxWidth * clamped),
                        );

                  return Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: animate
                          ? const Duration(milliseconds: 360)
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      width: targetWidth,
                      height: innerHeight,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: fillColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: LayoutBuilder(
                        builder: (context, fillConstraints) {
                          final w = fillConstraints.maxWidth;
                          if (w < 6) return const SizedBox.shrink();
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              // 底部 3D 暗边，呼应全站立体触感。
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                height: 3.5,
                                child: AnimatedContainer(
                                  duration: animate
                                      ? const Duration(milliseconds: 260)
                                      : Duration.zero,
                                  color: rimColor.withValues(alpha: 0.42),
                                ),
                              ),
                              // 顶部手绘胶囊高光条。
                              if (w >= 14)
                                Positioned(
                                  top: 2.5,
                                  left: 5,
                                  right: 5,
                                  height: 3.5,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.52,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              // 答对时一道利落的斜向高光扫过进度条。
                              if (animate && pulseTick > 0)
                                TweenAnimationBuilder<double>(
                                  key: ValueKey(pulseTick),
                                  tween: Tween(begin: 0.0, end: 1.0),
                                  duration: const Duration(milliseconds: 380),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, t, _) {
                                    if (t >= 1.0) {
                                      return const SizedBox.shrink();
                                    }
                                    return CustomPaint(
                                      painter: _BarShinePainter(progress: t),
                                    );
                                  },
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarShinePainter extends CustomPainter {
  final double progress;

  const _BarShinePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final bandWidth = (size.height * 1.4).clamp(18.0, 32.0);
    final startX = -bandWidth + (size.width + bandWidth * 2) * progress;
    final fade = math.sin(progress * math.pi).clamp(0.0, 1.0);
    final skew = size.height * 0.45;
    final path = Path()
      ..moveTo(startX + skew, 0)
      ..lineTo(startX + bandWidth + skew, 0)
      ..lineTo(startX + bandWidth, size.height)
      ..lineTo(startX, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = Colors.white.withValues(alpha: 0.45 * fade),
    );
  }

  @override
  bool shouldRepaint(covariant _BarShinePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 答题连对徽章：手绘描边火焰 + 2px 棕边立体胶囊，按连对数阶梯升温。
class _ComboBadge extends StatelessWidget {
  final int combo;
  final bool animate;

  const _ComboBadge({required this.combo, required this.animate});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final (
      Color fill,
      Color border,
      Color shadow,
      Color flameOuter,
      Color flameInner,
      double depth,
    ) = switch (combo) {
      >= 5 => (
        AppColors.mapGold,
        AppColors.shadow,
        AppColors.mapOrangeShadow,
        AppColors.mapOrange,
        AppColors.highlight,
        2.5,
      ),
      >= 3 => (
        AppColors.cheese,
        AppColors.shadow,
        AppColors.shadow,
        AppColors.mapOrange,
        AppColors.highlight,
        2.5,
      ),
      _ => (
        AppColors.learningBg,
        AppColors.border,
        AppColors.border,
        AppColors.stageReading,
        AppColors.cheese,
        2.0,
      ),
    };

    final badge = Padding(
      padding: EdgeInsets.only(bottom: depth),
      child: AnimatedContainer(
        duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
        decoration: ShapeDecoration(
          color: fill,
          shape: StadiumBorder(side: BorderSide(color: border, width: 2)),
          shadows: [BoxShadow(color: shadow, offset: Offset(0, depth))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ComboFlameIcon(
              size: 16,
              outerColor: flameOuter,
              innerColor: flameInner,
            ),
            const SizedBox(width: 4),
            Text(
              '$combo 连对',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w900,
                height: 1.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );

    if (!animate) return badge;

    return TweenAnimationBuilder<double>(
      key: ValueKey(combo),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      builder: (context, t, child) {
        final scale = 1.0 + 0.16 * math.sin(t * math.pi);
        final angle = 0.04 * math.sin(t * math.pi * 2) * (1.0 - t);
        return Transform.rotate(
          angle: angle,
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: badge,
    );
  }
}

/// 延续 CopperCoinIcon 2px 棕褐描边风格的手绘小火苗图标，替代系统 emoji。
class _ComboFlameIcon extends StatelessWidget {
  final double size;
  final Color outerColor;
  final Color innerColor;

  const _ComboFlameIcon({
    required this.size,
    required this.outerColor,
    required this.innerColor,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ComboFlamePainter(
        outerColor: outerColor,
        innerColor: innerColor,
      ),
    );
  }
}

class _ComboFlamePainter extends CustomPainter {
  final Color outerColor;
  final Color innerColor;

  const _ComboFlamePainter({
    required this.outerColor,
    required this.innerColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final outer = Path()
      ..moveTo(12.2 * s, 2.2 * s)
      ..cubicTo(15.6 * s, 6.2 * s, 19.6 * s, 9.5 * s, 19.6 * s, 14.3 * s)
      ..cubicTo(19.6 * s, 18.7 * s, 16.3 * s, 21.8 * s, 12.0 * s, 21.8 * s)
      ..cubicTo(7.7 * s, 21.8 * s, 4.4 * s, 18.7 * s, 4.4 * s, 14.3 * s)
      ..cubicTo(4.4 * s, 11.4 * s, 5.9 * s, 9.0 * s, 7.6 * s, 7.4 * s)
      ..cubicTo(7.5 * s, 9.3 * s, 8.6 * s, 10.4 * s, 9.5 * s, 10.4 * s)
      ..cubicTo(9.1 * s, 7.3 * s, 10.3 * s, 4.2 * s, 12.2 * s, 2.2 * s)
      ..close();

    final inner = Path()
      ..moveTo(12.2 * s, 10.6 * s)
      ..cubicTo(14.3 * s, 12.6 * s, 15.6 * s, 14.2 * s, 15.6 * s, 16.2 * s)
      ..cubicTo(15.6 * s, 18.3 * s, 14.0 * s, 19.8 * s, 12.0 * s, 19.8 * s)
      ..cubicTo(10.0 * s, 19.8 * s, 8.4 * s, 18.3 * s, 8.4 * s, 16.2 * s)
      ..cubicTo(8.4 * s, 14.2 * s, 9.8 * s, 12.6 * s, 12.2 * s, 10.6 * s)
      ..close();

    canvas.drawPath(outer, Paint()..color = outerColor);
    canvas.drawPath(inner, Paint()..color = innerColor);
    canvas.drawPath(
      outer,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ComboFlamePainter oldDelegate) =>
      oldDelegate.outerColor != outerColor ||
      oldDelegate.innerColor != innerColor;
}

class _ComboCheerBanner extends StatelessWidget {
  final double progress;
  final String message;

  const _ComboCheerBanner({required this.progress, required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    double opacity;
    double scale;
    double dy;

    if (progress < 0.18) {
      final t = (progress / 0.18).clamp(0.0, 1.0);
      final ease = Curves.easeOutBack.transform(t);
      opacity = Curves.easeOut.transform(t);
      scale = 0.86 + 0.14 * ease;
      dy = -10.0 * (1.0 - Curves.easeOut.transform(t));
    } else if (progress <= 0.76) {
      opacity = 1.0;
      scale = 1.0;
      dy = 0.0;
    } else {
      final t = ((progress - 0.76) / 0.24).clamp(0.0, 1.0);
      final ease = Curves.easeIn.transform(t);
      opacity = 1.0 - ease;
      scale = 1.0 - 0.05 * ease;
      dy = -8.0 * ease;
    }

    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Transform.scale(
          scale: scale,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: AppColors.learningBg,
              shape: const StadiumBorder(
                side: BorderSide(color: AppColors.border, width: 2),
              ),
              shadows: [
                const BoxShadow(color: AppColors.shadow, offset: Offset(0, 3)),
                BoxShadow(
                  color: AppColors.cheese.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 16, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Coinny(
                    size: 42,
                    mood: CoinnyMood.celebrate,
                    autoReplay: false,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Question? _questionFor(String itemKey) {
  final separator = itemKey.indexOf(':');
  if (separator <= 0 || separator >= itemKey.length - 1) return null;
  final type = itemKey.substring(0, separator);
  final input = itemKey.substring(separator + 1);
  if (KnowledgeCatalog.find(type, input) == null) return null;
  return KnowledgeCatalog.generateQuestion(type, input);
}
