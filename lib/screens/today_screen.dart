import 'package:flutter/material.dart';

import '../data/knowledge_catalog.dart';
import '../data/lesson_path.dart';
import '../services/srs_scheduler.dart';
import '../services/storage_service.dart';
import '../services/sync/sync_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/tactile.dart';
import 'lesson_flow.dart';
import 'study_session_screen.dart';

/// 今日：复习到期卡片，以及地图上的下一课。新知识只从课里引入。
class TodayScreen extends StatefulWidget {
  final VoidCallback? onOpenChapters;

  const TodayScreen({super.key, this.onOpenChapters});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  List<String> _dueKeys = const [];
  int _streak = 0;
  Set<String> _completed = {};
  Lesson? _next;
  bool _loading = true;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    SyncEngine.dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SyncEngine.dataVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final cards = await StorageService.loadCards();
    final completed = await StorageService.loadCompletedLessons();
    final plan = SrsScheduler.planToday(
      catalogOrder: [for (final item in KnowledgeCatalog.items) item.itemKey],
      cards: cards,
      now: now,
    );
    if (!mounted) return;
    setState(() {
      _dueKeys = plan.dueKeys;
      _streak = SrsScheduler.studyStreakDays(cards.values, now);
      _completed = completed;
      _next = LessonPath.current(completed);
      _loading = false;
    });
  }

  Future<void> _review() async {
    if (_starting || _dueKeys.isEmpty) return;
    setState(() {
      _starting = true;
    });
    try {
      final keys = _dueKeys;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) =>
              StudySessionScreen(
                title: '今日复习',
                analyticsMode: 'today_review',
                loadItemKeys: () async => keys,
              ),
        ),
      );
      if (mounted) await _load();
    } finally {
      if (mounted) {
        setState(() {
          _starting = false;
        });
      }
    }
  }

  Future<void> _startNext(Lesson lesson) async {
    if (_starting) return;
    setState(() {
      _starting = true;
    });
    try {
      await startLesson(context, lesson);
      if (mounted) await _load();
    } finally {
      if (mounted) {
        setState(() {
          _starting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final next = _next;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: '今日学习',
            badge: Pill(
              label: _dateLabel(DateTime.now()),
              background: scheme.surface,
              foreground: scheme.primaryContainer,
              border: AppColors.border,
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 32,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _StreakCard(days: _streak),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _CountCard(
                                    tag: '待温故',
                                    tagIcon: Icons.history,
                                    label: '到期复习',
                                    hint: '巩固遗忘曲线',
                                    value: _dueKeys.length,
                                    unit: '个',
                                    accent: scheme.primary,
                                    tagBackground: scheme.surfaceContainer,
                                    tagForeground: scheme.primaryContainer,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _CountCard(
                                    tag: '课程',
                                    tagIcon: Icons.route,
                                    label: '已学完',
                                    hint: '共 ${LessonPath.lessons.length} 课',
                                    value: _completed.length,
                                    unit: '课',
                                    accent: scheme.secondary,
                                    tagBackground: scheme.secondaryContainer,
                                    tagForeground: scheme.onSecondaryContainer,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            if (_dueKeys.isNotEmpty)
                              TactileButton(
                                label: '开始复习',
                                icon: Icons.play_circle,
                                trailingIcon: Icons.arrow_forward,
                                large: true,
                                onPressed: _starting ? null : _review,
                              )
                            else
                              Text(
                                '今天没有到期的复习',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            const SizedBox(height: 16),
                            if (next != null)
                              _NextLessonCard(
                                lesson: next,
                                completed: _completed,
                                onStart: _starting
                                    ? null
                                    : () => _startNext(next),
                              )
                            else
                              Text(
                                '全部课程都学完了',
                                textAlign: TextAlign.center,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                            if (widget.onOpenChapters != null) ...[
                              const SizedBox(height: 12),
                              TactileButton(
                                label: '去地图看看',
                                icon: Icons.map,
                                style: TactileButtonStyle.secondary,
                                onPressed: widget.onOpenChapters,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _dateLabel(DateTime date) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '${date.month}月${date.day}日 周${weekdays[date.weekday - 1]}';
}

class _StreakCard extends StatelessWidget {
  final int days;

  const _StreakCard({required this.days});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TactileCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                scheme.tertiaryFixed.withValues(alpha: 0.4),
                AppColors.card,
              ),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.border, offset: Offset(0, 2)),
              ],
            ),
            child: Icon(
              Icons.local_fire_department,
              color: days > 0 ? scheme.primaryContainer : scheme.outline,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '连续打卡 ',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      TextSpan(
                        text: '$days',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      TextSpan(
                        text: ' 天',
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: scheme.primary),
                      ),
                    ],
                  ),
                ),
                Text(
                  days > 0 ? '好棒！保持节奏，记忆更深刻～' : '今天开始，每天几分钟就够',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: scheme.outline),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  final String tag;
  final IconData tagIcon;
  final String label;
  final String hint;
  final int value;
  final String unit;
  final Color accent;
  final Color tagBackground;
  final Color tagForeground;

  const _CountCard({
    required this.tag,
    required this.tagIcon,
    required this.label,
    required this.hint,
    required this.value,
    required this.unit,
    required this.accent,
    required this.tagBackground,
    required this.tagForeground,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TactileCard(
      child: Column(
        children: [
          Pill(
            label: tag,
            icon: tagIcon,
            background: tagBackground,
            foreground: tagForeground,
            border: tagForeground.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$value',
                  style: Theme.of(
                    context,
                  ).textTheme.displaySmall?.copyWith(color: accent, height: 1),
                ),
                TextSpan(
                  text: ' $unit',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: scheme.outline),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            hint,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: scheme.outline),
          ),
        ],
      ),
    );
  }
}

/// 地图上的下一课：单元、课名、单元进度和开始按钮。
class _NextLessonCard extends StatelessWidget {
  final Lesson lesson;
  final Set<String> completed;
  final VoidCallback? onStart;

  const _NextLessonCard({
    required this.lesson,
    required this.completed,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unit = LessonPath.unitOf(lesson);
    final done = unit.completedCount(completed);
    final total = unit.lessons.length;
    return TactileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.route, color: scheme.primaryContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${unit.stage.title} · ${unit.title}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: scheme.primary),
                ),
              ),
              Pill(
                label: '$done/$total',
                background: scheme.surfaceContainer,
                foreground: scheme.onSurfaceVariant,
                border: AppColors.border.withValues(alpha: 0.2),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TactileProgressBar(
            value: total == 0 ? 0 : done / total,
            color: scheme.secondary,
            height: 12,
          ),
          const SizedBox(height: 14),
          Text(
            '下一课：${lesson.title}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          TactileButton(
            label: lesson.isTest ? '开始测验' : '开始这一课',
            icon: Icons.play_circle,
            trailingIcon: Icons.arrow_forward,
            large: true,
            onPressed: onStart,
          ),
        ],
      ),
    );
  }
}
