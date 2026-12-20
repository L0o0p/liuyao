/// 一次练习要做的题，按知识点键排队。练习页每答完一题调用 [record]。
abstract class StudyQueue {
  /// 当前要做的知识点。做完了为空。
  String? get currentKey;

  /// 当前题的序号，从 0 起。
  int get position;

  /// 本次总题数。课里答错会在末尾补题，总数随之增加。
  int get total;

  /// 当前题所在阶段：first / second / fill / retry。
  String get currentPhase;

  void record({required bool correct});
}

/// 进入时排好的一串题，答错不追加。
class FixedStudyQueue implements StudyQueue {
  final List<String> keys;
  int _position = 0;

  FixedStudyQueue(this.keys);

  @override
  String? get currentKey => _position < keys.length ? keys[_position] : null;

  @override
  int get position => _position;

  @override
  int get total => keys.length;

  @override
  String get currentPhase => 'first';

  @override
  void record({required bool correct}) {
    if (_position < keys.length) _position++;
  }
}
