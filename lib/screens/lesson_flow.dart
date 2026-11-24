import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/lesson_path.dart';
import '../services/lesson_run.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/atlas_table_view.dart';
import '../widgets/tactile.dart';
import 'study_session_screen.dart';

/// 打开一课或一次测验。打完就记为完成，再换成对应级别的完成页。
Future<void> startLesson(BuildContext context, Lesson lesson) async {
  final unit = LessonPath.unitOf(lesson);
  final number = unit.lessons.indexOf(lesson) + 1;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => StudySessionScreen(
        title: lesson.title,
        showTeachingCards: false,
        intro: lesson.isTest
            ? null
            : SessionIntro(
                badge: '第 $number 课，共 ${unit.lessons.length} 课',
                title: lesson.title,
                subtitle: '本课 ${lesson.itemKeys.length} 条，先看一遍表和口诀，再开始答题。',
                tables: lesson.tables,
                mnemonic: lesson.mnemonic,
              ),
        loadQueue: () async {
          final cards = await StorageService.loadCards();
          if (lesson.isTest) {
            return LessonRun.test(
              lessonKeys: [
                for (final other in unit.regularLessons) other.itemKeys,
              ],
              cards: cards,
            );
          }
          final completed = await StorageService.loadCompletedLessons();
          return LessonRun.lesson(
            lessonKeys: lesson.itemKeys,
            reviewKeys: lessonReviewKeys(
              lesson: lesson,
              completed: completed,
              cards: cards,
              now: DateTime.now(),
            ),
          );
        },
        onFinished: (result) async {
          final before = await StorageService.loadCompletedLessons();
          await StorageService.markLessonCompleted(lesson.id);
          final after = {...before, lesson.id};
          return LessonCompleteScreen(
            lesson: lesson,
            result: result,
            completed: after,
            level: completionLevel(unit: unit, before: before, after: after),
          );
        },
      ),
    ),
  );
}

enum CompletionLevel { lesson, unit, stage }

/// 这一课让单元、阶段从未完成变成完成时，升到对应级别。
CompletionLevel completionLevel({
  required LessonUnit unit,
  required Set<String> before,
  required Set<String> after,
}) {
  if (unit.isCompleted(before) || !unit.isCompleted(after)) {
    return CompletionLevel.lesson;
  }
  final stageUnits = LessonPath.unitsOfStage(unit.stage.id);
  if (stageUnits.every((other) => other.isCompleted(after))) {
    return CompletionLevel.stage;
  }
  return CompletionLevel.unit;
}

class LessonCompleteScreen extends StatefulWidget {
  final Lesson lesson;
  final SessionResult result;
  final Set<String> completed;
  final CompletionLevel level;

  const LessonCompleteScreen({
    super.key,
    required this.lesson,
    required this.result,
    required this.completed,
    required this.level,
  });

  @override
  State<LessonCompleteScreen> createState() => _LessonCompleteScreenState();
}

class _LessonCompleteScreenState extends State<LessonCompleteScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.level == CompletionLevel.lesson) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.heavyImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unit = LessonPath.unitOf(widget.lesson);
    final stage = unit.stage;
    final (
      IconData icon,
      Color color,
      String headline,
      String subtitle,
    ) = switch (widget.level) {
      CompletionLevel.lesson => (
        Icons.check_rounded,
        scheme.secondary,
        widget.lesson.isTest ? '测验完成' : '本课完成',
        widget.lesson.title,
      ),
      CompletionLevel.unit => (
        Icons.emoji_events_rounded,
        AppColors.cheese,
        '${unit.title} · 学完',
        '这个单元的 ${unit.lessons.length} 课全部完成。',
      ),
      CompletionLevel.stage => (
        Icons.workspace_premium_rounded,
        AppColors.cheese,
        '${stage.title}完成',
        _stageNext(stage.id),
      ),
    };
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 24),
                        SpringEntry(
                          child: Center(
                            child: Container(
                              width: widget.level == CompletionLevel.lesson
                                  ? 96
                                  : 120,
                              height: widget.level == CompletionLevel.lesson
                                  ? 96
                                  : 120,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.border,
                                  width: 3,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: AppColors.border,
                                    offset: Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Icon(
                                icon,
                                size: widget.level == CompletionLevel.lesson
                                    ? 56
                                    : 68,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          headline,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 20),
                        _ResultRow(result: widget.result),
                        const SizedBox(height: 16),
                        ...switch (widget.level) {
                          CompletionLevel.lesson => [
                            _UnitProgress(
                              unit: unit,
                              completed: widget.completed,
                            ),
                          ],
                          CompletionLevel.unit => _unitSummary(unit),
                          CompletionLevel.stage => [
                            _StageSummary(stageId: stage.id),
                          ],
                        },
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TactileButton(
                  label: '继续',
                  trailingIcon: Icons.arrow_forward,
                  large: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _unitSummary(LessonUnit unit) {
    return [
      TactileCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle(title: '这个单元学了'),
            const SizedBox(height: 8),
            for (final lesson in unit.regularLessons)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      size: 18,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(lesson.title)),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      MnemonicCard(
        title: '口诀',
        text: [for (final chapter in unit.chapters) chapter.summary].join('\n'),
      ),
    ];
  }
}

String _stageNext(String stageId) {
  return switch (stageId) {
    'symbols' => '接下来进入起卦装盘：摇卦、空亡、六十四卦，学完就能自己装出一个卦。',
    'casting' => '接下来进入断卦实战：定用神、判断旺相。',
    _ => '全部课程都学完了。之后的复习在「今日」里继续。',
  };
}

class _ResultRow extends StatelessWidget {
  final SessionResult result;

  const _ResultRow({required this.result});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = result.answered == 0
        ? 0
        : (result.correct * 100 / result.answered).round();
    Widget cell(String label, String value, Color color) {
      return Expanded(
        child: TactileCard(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(color: color),
              ),
              const SizedBox(height: 2),
              Text(label, style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        cell('答题', '${result.answered}', scheme.primary),
        const SizedBox(width: 12),
        cell('答对', '${result.correct}', scheme.secondary),
        const SizedBox(width: 12),
        cell('正确率', '$percent%', scheme.primary),
      ],
    );
  }
}

class _UnitProgress extends StatelessWidget {
  final LessonUnit unit;
  final Set<String> completed;

  const _UnitProgress({required this.unit, required this.completed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = unit.completedCount(completed);
    final total = unit.lessons.length;
    return TactileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  unit.title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: scheme.primary),
                ),
              ),
              Text(
                '$done/$total',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
          const SizedBox(height: 10),
          TactileProgressBar(
            value: total == 0 ? 0 : done / total,
            color: scheme.secondary,
          ),
        ],
      ),
    );
  }
}

class _StageSummary extends StatelessWidget {
  final String stageId;

  const _StageSummary({required this.stageId});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TactileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(title: '这个阶段学完了'),
          const SizedBox(height: 8),
          for (final unit in LessonPath.unitsOfStage(stageId))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.check_circle, size: 18, color: scheme.secondary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(unit.title)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
