import 'dart:math';

import '../data/knowledge_catalog.dart';
import '../data/lesson_path.dart';
import '../models/srs_card.dart';
import 'srs_scheduler.dart';
import 'study_queue.dart';

/// 一课或一次测验的题目队列。
///
/// 普通课：本课知识点各出一题；不到 [lessonTarget] 题时本课知识点再出一轮，
/// 第一轮答错的优先；还不够就用复习题补。测验从整个单元里抽。
/// 两者都把答错的知识点在末尾再出一次，每个知识点只补一次。
class LessonRun implements StudyQueue {
  static const int lessonTarget = 12;
  static const int testSize = 15;

  final Random _random;
  final List<String> _lessonKeys;
  final List<String> _queue;
  final List<String> _phases;
  final List<String> _fill;
  final int _secondRoundSize;

  final Set<String> _missedInFirstRound = {};
  final Set<String> _retryKeys = {};
  final List<String> _retries = [];
  var _secondRoundAdded = false;
  var _fillAdded = false;
  var _retriesAdded = false;
  var _position = 0;

  LessonRun._({
    required Random random,
    required List<String> lessonKeys,
    required List<String> firstRound,
    required List<String> fill,
    required int secondRoundSize,
  }) : _random = random,
       _lessonKeys = lessonKeys,
       _queue = firstRound,
       _phases = [for (final _ in firstRound) 'first'],
       _fill = fill,
       _secondRoundSize = secondRoundSize {
    _advancePhases();
  }

  /// [reviewKeys] 按优先级排好，本课知识点会被跳过。
  factory LessonRun.lesson({
    required List<String> lessonKeys,
    required List<String> reviewKeys,
    Random? random,
  }) {
    final rng = random ?? Random();
    final n = lessonKeys.length;
    final second = n < lessonTarget ? min(n, lessonTarget - n) : 0;
    final own = lessonKeys.toSet();
    final fill = reviewKeys
        .where((key) => !own.contains(key))
        .toSet()
        .take(max(0, lessonTarget - n - second))
        .toList();
    return LessonRun._(
      random: rng,
      lessonKeys: List.of(lessonKeys),
      firstRound: spreadQueue(List.of(lessonKeys)..shuffle(rng), rng),
      fill: spreadQueue(fill..shuffle(rng), rng),
      secondRoundSize: second,
    );
  }

  /// 每课至少 2 题，其余按薄弱程度补到 [testSize]，单元不够这么多条就全考。
  factory LessonRun.test({
    required List<List<String>> lessonKeys,
    required Map<String, SrsCard> cards,
    Random? random,
  }) {
    final rng = random ?? Random();
    final all = <String>{for (final keys in lessonKeys) ...keys};
    final size = min(testSize, all.length);
    final picked = <String>{};
    for (final keys in lessonKeys) {
      picked.addAll(rankByWeakness(keys, cards, rng).take(2));
    }
    final rest = rankByWeakness(
      all.where((key) => !picked.contains(key)).toList(),
      cards,
      rng,
    );
    picked.addAll(rest.take(max(0, size - picked.length)));
    return LessonRun._(
      random: rng,
      lessonKeys: const [],
      firstRound: spreadQueue(picked.toList()..shuffle(rng), rng),
      fill: const [],
      secondRoundSize: 0,
    );
  }

  @override
  String? get currentKey =>
      _position < _queue.length ? _queue[_position] : null;

  @override
  int get position => _position;

  @override
  String get currentPhase =>
      _position < _phases.length ? _phases[_position] : 'first';

  @override
  int get total {
    final second = _secondRoundAdded ? 0 : _secondRoundSize;
    final fill = _fillAdded ? 0 : _fill.length;
    final retries = _retriesAdded ? 0 : _retries.length;
    return _queue.length + second + fill + retries;
  }

  @override
  void record({required bool correct}) {
    final key = currentKey;
    if (key == null) return;
    if (!correct) {
      if (!_secondRoundAdded && _position < _lessonKeys.length) {
        _missedInFirstRound.add(key);
      }
      if (!_retriesAdded && _retryKeys.add(key)) _retries.add(key);
    }
    _position++;
    _advancePhases();
  }

  /// 当前一段做完时接上下一段：第二轮、补足、错题重做。
  void _advancePhases() {
    while (_position >= _queue.length) {
      if (!_secondRoundAdded) {
        _secondRoundAdded = true;
        _append(_secondRound(), 'second');
      } else if (!_fillAdded) {
        _fillAdded = true;
        _append(_fill, 'fill');
      } else if (!_retriesAdded) {
        _retriesAdded = true;
        _append(_retries, 'retry');
      } else {
        return;
      }
    }
  }

  List<String> _secondRound() {
    if (_secondRoundSize == 0) return const [];
    final missed = [
      for (final key in _lessonKeys)
        if (_missedInFirstRound.contains(key)) key,
    ]..shuffle(_random);
    final others = [
      for (final key in _lessonKeys)
        if (!_missedInFirstRound.contains(key)) key,
    ]..shuffle(_random);
    return [...missed, ...others].take(_secondRoundSize).toList()
      ..shuffle(_random);
  }

  void _append(List<String> keys, String phase) {
    if (keys.isEmpty) return;
    final previous = _queue.isEmpty ? null : _queue.last;
    final spread = spreadQueue(List.of(keys), _random, previous: previous);
    _queue.addAll(spread);
    _phases.addAll([for (final _ in spread) phase]);
  }
}

/// 相邻两题不要是同一张卡，也不要互为正反向（卦名→卦象、卦象→卦名）。尽力而为。
List<String> spreadQueue(List<String> keys, Random random, {String? previous}) {
  for (var i = 0; i < keys.length; i++) {
    final before = i == 0 ? previous : keys[i - 1];
    if (before == null || !_tooClose(before, keys[i])) continue;
    for (var j = i + 1; j < keys.length; j++) {
      if (_tooClose(before, keys[j])) continue;
      final swap = keys[i];
      keys[i] = keys[j];
      keys[j] = swap;
      break;
    }
  }
  return keys;
}

bool _tooClose(String a, String b) {
  if (a == b) return true;
  final left = KnowledgeCatalog.byKey(a);
  final right = KnowledgeCatalog.byKey(b);
  if (left == null || right == null) return false;
  return left.correctAnswer == right.input && right.correctAnswer == left.input;
}

/// 没学过、学习中、答错过的在前，其余按到期先后；同档随机。
List<String> rankByWeakness(
  List<String> keys,
  Map<String, SrsCard> cards,
  Random random,
) {
  int tier(String key) {
    final card = cards[key];
    if (card == null) return 0;
    if (card.state == SrsState.learning) return 1;
    if (card.lapses > 0) return 2;
    return 3;
  }

  final tieBreak = {for (final key in keys) key: random.nextDouble()};
  return List.of(keys)..sort((a, b) {
    final byTier = tier(a).compareTo(tier(b));
    if (byTier != 0) return byTier;
    final left = cards[a];
    final right = cards[b];
    if (left != null && right != null) {
      final byDue = left.dueAt.compareTo(right.dueAt);
      if (byDue != 0) return byDue;
    }
    return tieBreak[a]!.compareTo(tieBreak[b]!);
  });
}

/// 补足用的复习题：本单元已完成的其他课；本单元还没有时取上一单元。
/// 到期和学习中的在前。
List<String> lessonReviewKeys({
  required Lesson lesson,
  required Set<String> completed,
  required Map<String, SrsCard> cards,
  required DateTime now,
}) {
  final unit = LessonPath.unitOf(lesson);
  var pool = [
    for (final other in unit.regularLessons)
      if (other.id != lesson.id && completed.contains(other.id))
        ...other.itemKeys,
  ];
  if (pool.isEmpty) {
    final index = LessonPath.units.indexOf(unit);
    if (index > 0) pool = LessonPath.units[index - 1].itemKeys;
  }
  return SrsScheduler.moduleQueue(moduleItemKeys: pool, cards: cards, now: now);
}
