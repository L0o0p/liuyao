import 'dart:async';

import 'package:flutter/material.dart';

import '../data/atlas_tables.dart';
import '../data/chapters.dart';
import '../data/knowledge_catalog.dart';
import '../data/teaching_notes.dart';
import '../models/question.dart';
import '../models/srs_card.dart';
import '../services/srs_scheduler.dart';
import '../services/storage_service.dart';
import '../services/study_queue.dart';
import '../services/sync/sync_engine.dart';
import '../theme/app_theme.dart';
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

  const StudySessionScreen({
    super.key,
    required this.title,
    this.loadItemKeys,
    this.loadQueue,
    this.restEvery,
    this.intro,
    this.showTeachingCards = true,
    this.onFinished,
  }) : assert((loadItemKeys == null) != (loadQueue == null));

  @override
  State<StudySessionScreen> createState() => _StudySessionScreenState();
}

class _StudySessionScreenState extends State<StudySessionScreen> {
  final Map<String, SrsCard> _cards = {};
  final Set<String> _missedKeys = {};
  StudyQueue? _queue;
  Question? _question;
  int _answered = 0;
  int _correct = 0;
  bool _lastCorrect = false;
  bool _loading = true;
  bool _prepared = false;
  bool _showTeaching = false;
  bool _introSeen = false;
  bool _finishing = false;
  String? _error;
  Future<void>? _ready;
  Future<void>? _pendingGrade;

  /// 当前这道题作答前在查表页停留的总时长，评分时从答题用时里扣掉。
  Duration _lookupTime = Duration.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    unawaited(SyncEngine.instance.sync());
    super.dispose();
  }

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
        _loading = false;
      });
      _schedulePrepare();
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
  }

  Future<void> _handleCorrect(Duration elapsed) async {
    await _grade(true, elapsed);
    if (!mounted) return;
    await _advance();
  }

  Future<void> _handleWrong(Duration elapsed) async {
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
    });
    _schedulePrepare();
  }

  Future<void> _finish() async {
    _finishing = true;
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final chapter = _currentChapter;
    final scheme = Theme.of(context).colorScheme;
    final queue = _queue;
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
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showProgress)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          '${position + 1}/${queue.total}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: scheme.primary),
                        ),
                      ),
                    if (chapter != null)
                      TactileCard(
                        onTap: () => _openTables(chapter),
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
                    else if (!showProgress)
                      const SizedBox(width: 40),
                  ],
                ),
              ),
              if (showProgress)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                  child: TactileProgressBar(
                    value: _answered / queue.total,
                    color: scheme.secondary,
                    height: 10,
                  ),
                ),
              Expanded(child: _buildBody()),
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
          setState(() {
            _introSeen = true;
          });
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
          setState(() {
            _showTeaching = false;
          });
        },
      );
    }
    return SafeArea(
      child: FlipCard(
        key: ValueKey('${queue.position}:${question.itemKey}:${question.text}'),
        question: question,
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

Question? _questionFor(String itemKey) {
  final separator = itemKey.indexOf(':');
  if (separator <= 0 || separator >= itemKey.length - 1) return null;
  final type = itemKey.substring(0, separator);
  final input = itemKey.substring(separator + 1);
  if (KnowledgeCatalog.find(type, input) == null) return null;
  return KnowledgeCatalog.generateQuestion(type, input);
}
