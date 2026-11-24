import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/chapters.dart';
import '../data/knowledge_catalog.dart';
import '../data/lesson_path.dart';
import '../models/srs_card.dart';
import '../services/storage_service.dart';
import '../services/study_reminder.dart';
import '../services/study_reminder_plan.dart';
import '../services/sync/sync_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/mastery_counts.dart' show InfoNote;
import '../widgets/tactile.dart';
import 'study_session_screen.dart';

/// 里程碑（学完的单元和阶段）、薄弱点，以及学习提醒、数据导入导出、清空卡片等设置。
class MineScreen extends StatefulWidget {
  const MineScreen({super.key});

  @override
  State<MineScreen> createState() => _MineScreenState();
}

class _MineScreenState extends State<MineScreen> {
  Map<String, SrsCard> _cards = {};
  Set<String> _completed = {};
  bool _loading = true;
  bool _transferring = false;
  bool _studiedToday = false;
  bool _reminderBusy = false;
  StudyReminderSettings _reminder = StudyReminderSettings.defaults;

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
    final introduced = await StorageService.groupsIntroducedOn(now);
    final reminder = await StudyReminderPrefs.load();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _completed = completed;
      _reminder = reminder;
      _studiedToday =
          introduced.isNotEmpty ||
          StudyReminderPlan.reviewedOn(
            cards.values.map((card) => card.lastReviewedAt),
            now,
          );
      _loading = false;
    });
  }

  Future<void> _setReminderEnabled(bool enabled) async {
    if (_reminderBusy) return;
    setState(() {
      _reminderBusy = true;
    });
    try {
      if (enabled) {
        final granted = await StudyReminder.instance.requestPermission();
        if (!granted) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('系统没有允许通知。请到系统设置的通知里打开本应用。')),
          );
          return;
        }
      }
      await StudyReminderPrefs.save(_reminder.copyWith(enabled: enabled));
      await StudyReminder.instance.refresh();
      await _load();
    } finally {
      if (mounted) {
        setState(() {
          _reminderBusy = false;
        });
      }
    }
  }

  Future<void> _pickReminderTime() async {
    if (_reminderBusy) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _reminder.hour, minute: _reminder.minute),
      helpText: '提醒时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked == null) return;
    setState(() {
      _reminderBusy = true;
    });
    try {
      await StudyReminderPrefs.save(
        _reminder.copyWith(hour: picked.hour, minute: picked.minute),
      );
      await StudyReminder.instance.refresh();
      await _load();
    } finally {
      if (mounted) {
        setState(() {
          _reminderBusy = false;
        });
      }
    }
  }

  /// 导出复习卡片，交给系统分享面板。
  Future<void> _exportLearningData() async {
    if (_transferring) return;
    setState(() {
      _transferring = true;
    });
    try {
      final document = await SyncEngine.instance.exportDocument();
      final file = File(
        '${Directory.systemTemp.path}/liuyao-learning-data.json',
      );
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(document),
      );
      if (!mounted) return;
      final box = context.findRenderObject();
      final origin = box is RenderBox && box.hasSize
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: '六爻学习数据',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导出失败：$e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _transferring = false;
        });
      }
    }
  }

  /// 选择导出文件，按合并规则导入，不覆盖本地较新的数据。
  Future<void> _importLearningData() async {
    if (_transferring) return;
    setState(() {
      _transferring = true;
    });
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final picked = result.files.single;
      final String raw;
      if (picked.bytes != null) {
        raw = utf8.decode(picked.bytes!);
      } else if (picked.path != null) {
        raw = await File(picked.path!).readAsString();
      } else {
        throw const FormatException('无法读取所选文件');
      }

      final summary = await SyncEngine.instance.importJson(raw);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已导入 ${summary.applied} 条，本地保留 ${summary.keptLocal} 条'),
        ),
      );
    } on FormatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入失败：$e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _transferring = false;
        });
      }
    }
  }

  Future<void> _practiceWeak(List<String> keys) async {
    if (keys.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) =>
            StudySessionScreen(title: '弱点练习', loadItemKeys: () async => keys),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空全部卡片'),
        content: const Text('确定要清掉全部复习卡片吗？所有知识点都会变成未学。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.wrong),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await StorageService.clearAllCards();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已清掉全部卡片')));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weak = _weakPoints();
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    RoundIconButton(
                      icon: Icons.arrow_back,
                      tooltip: '返回',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Text(
                        '我的',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    RoundIconButton(
                      icon: Icons.refresh,
                      tooltip: '刷新',
                      onPressed: _load,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        children: [
                          _MilestonesCard(completed: _completed),
                          const SizedBox(height: 12),
                          _WeakPointsCard(
                            items: weak,
                            onPractice: () =>
                                _practiceWeak([for (final w in weak) w.key]),
                          ),
                          const SizedBox(height: 12),
                          _ReminderCard(
                            settings: _reminder,
                            cards: _cards,
                            studiedToday: _studiedToday,
                            busy: _reminderBusy,
                            onEnabled: _setReminderEnabled,
                            onPickTime: _pickReminderTime,
                          ),
                          const SizedBox(height: 12),
                          _TransferCard(
                            busy: _transferring,
                            onExport: _exportLearningData,
                            onImport: _importLearningData,
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.warning_amber,
                                size: 16,
                                color: scheme.outline,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '敏感数据管理区',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.outline),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TactileButton(
                            label: '清空全部卡片',
                            icon: Icons.delete_forever,
                            style: TactileButtonStyle.danger,
                            onPressed: _clearAll,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '此操作将移除本地复习进度，建议提前导出备份',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.outline),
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

  /// 答错次数最多的几条知识点，供「弱点练习」。只取确实错过的。
  List<_WeakItem> _weakPoints() {
    final weak = <_WeakItem>[];
    for (final card in _cards.values) {
      if (card.lapses <= 0) continue;
      final item = KnowledgeCatalog.byKey(card.itemKey);
      if (item == null) continue;
      weak.add(
        _WeakItem(
          key: card.itemKey,
          text: item.text,
          unitTitle: _unitTitleOf(card.itemKey),
          lapses: card.lapses,
          correctStreak: card.correctStreak,
        ),
      );
    }
    weak.sort((a, b) {
      final byLapses = b.lapses.compareTo(a.lapses);
      if (byLapses != 0) return byLapses;
      return a.correctStreak.compareTo(b.correctStreak);
    });
    return weak.take(5).toList();
  }

  String? _unitTitleOf(String itemKey) {
    for (final unit in LessonPath.units) {
      if (unit.itemKeys.contains(itemKey)) return unit.title;
    }
    return null;
  }
}

class _WeakItem {
  final String key;
  final String text;
  final String? unitTitle;
  final int lapses;
  final int correctStreak;

  const _WeakItem({
    required this.key,
    required this.text,
    required this.unitTitle,
    required this.lapses,
    required this.correctStreak,
  });
}

/// 里程碑：已学完的课数，以及每个阶段的单元进度和学完徽章。
class _MilestonesCard extends StatelessWidget {
  final Set<String> completed;

  const _MilestonesCard({required this.completed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final doneLessons = LessonPath.lessons
        .where((lesson) => completed.contains(lesson.id))
        .length;
    final totalLessons = LessonPath.lessons.length;
    final current = LessonPath.current(completed);
    final currentUnitId = current == null
        ? null
        : LessonPath.unitOf(current).id;
    return TactileCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: '里程碑',
            icon: Icons.emoji_events_outlined,
            trailing: Pill(
              label: '已学完 $doneLessons/$totalLessons 课',
              background: scheme.surfaceContainerHigh,
              foreground: scheme.onSurfaceVariant,
              border: AppColors.border.withValues(alpha: 0.2),
            ),
          ),
          const SizedBox(height: 14),
          for (final stage in ChapterStages.all) ...[
            _StageMilestone(
              stage: stage,
              completed: completed,
              currentUnitId: currentUnitId,
            ),
            if (stage != ChapterStages.all.last) const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _StageMilestone extends StatelessWidget {
  final ChapterStage stage;
  final Set<String> completed;
  final String? currentUnitId;

  const _StageMilestone({
    required this.stage,
    required this.completed,
    required this.currentUnitId,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final units = LessonPath.unitsOfStage(stage.id);
    final doneUnits = units.where((u) => u.isCompleted(completed)).length;
    final stageDone = doneUnits == units.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              stageDone ? Icons.check_circle : Icons.flag_outlined,
              size: 18,
              color: stageDone ? AppColors.masteredBar : scheme.outline,
            ),
            const SizedBox(width: 6),
            Text(
              stage.title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const Spacer(),
            Text(
              '$doneUnits/${units.length} 单元',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.outline),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final unit in units)
              _UnitBadge(
                title: unit.title,
                done: unit.isCompleted(completed),
                current: unit.id == currentUnitId,
              ),
          ],
        ),
      ],
    );
  }
}

class _UnitBadge extends StatelessWidget {
  final String title;
  final bool done;
  final bool current;

  const _UnitBadge({
    required this.title,
    required this.done,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color bg;
    final Color fg;
    final IconData? icon;
    if (done) {
      bg = AppColors.masteredBar.withValues(alpha: 0.18);
      fg = scheme.primary;
      icon = Icons.check;
    } else if (current) {
      bg = scheme.secondaryContainer;
      fg = scheme.onSecondaryContainer;
      icon = Icons.play_arrow;
    } else {
      bg = scheme.surfaceContainerHigh;
      fg = scheme.outline;
      icon = Icons.lock_outline;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

/// 薄弱点：答错最多的几条知识点，可直接去练。
class _WeakPointsCard extends StatelessWidget {
  final List<_WeakItem> items;
  final VoidCallback onPractice;

  const _WeakPointsCard({required this.items, required this.onPractice});

  @override
  Widget build(BuildContext context) {
    return TactileCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(title: '薄弱点', icon: Icons.trending_down),
          const SizedBox(height: 4),
          if (items.isEmpty)
            Text(
              '还没有答错记录。做几课后，这里会列出你最常错的知识点。',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            Text(
              '你最常答错的知识点，针对性练一练。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            for (final item in items) ...[
              _WeakRow(item: item),
              if (item != items.last) const Divider(height: 18),
            ],
            const SizedBox(height: 16),
            TactileButton(
              label: '去练这些',
              icon: Icons.fitness_center,
              trailingIcon: Icons.arrow_forward,
              onPressed: onPractice,
            ),
          ],
        ],
      ),
    );
  }
}

class _WeakRow extends StatelessWidget {
  final _WeakItem item;

  const _WeakRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.text, style: Theme.of(context).textTheme.bodyMedium),
              if (item.unitTitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  item.unitTitle!,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: scheme.outline),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Pill(
          label: '错 ${item.lapses} 次',
          icon: Icons.close,
          background: AppColors.wrong.withValues(alpha: 0.12),
          foreground: AppColors.wrong,
          border: AppColors.wrong.withValues(alpha: 0.3),
        ),
      ],
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final StudyReminderSettings settings;
  final Map<String, SrsCard> cards;
  final bool studiedToday;
  final bool busy;
  final ValueChanged<bool> onEnabled;
  final VoidCallback onPickTime;

  const _ReminderCard({
    required this.settings,
    required this.cards,
    required this.studiedToday,
    required this.busy,
    required this.onEnabled,
    required this.onPickTime,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final slots = settings.enabled
        ? previewReminderSlots(
            cards: cards,
            studiedToday: studiedToday,
            settings: settings,
            now: now,
          )
        : const <ReminderSlot>[];
    return TactileCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: '学习提醒',
            icon: Icons.notifications_outlined,
            trailing: Switch.adaptive(
              value: settings.enabled,
              activeTrackColor: AppColors.masteredBar,
              onChanged: busy ? null : onEnabled,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '每天到点提醒复习或学一组新的。提醒只登记在这台手机上。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('提醒时间', style: Theme.of(context).textTheme.bodyMedium),
              const Spacer(),
              TextButton(
                onPressed: busy ? null : onPickTime,
                child: Text(
                  formatReminderClock(settings.hour, settings.minute),
                ),
              ),
            ],
          ),
          if (settings.enabled) ...[
            const SizedBox(height: 4),
            InfoNote(
              text: slots.isEmpty
                  ? '接下来没有需要提醒的复习。'
                  : describeReminderSlot(slots.first, now),
            ),
          ] else
            Text(
              '打开后，系统会询问通知权限。',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: scheme.outline),
            ),
        ],
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  final bool busy;
  final VoidCallback onExport;
  final VoidCallback onImport;

  const _TransferCard({
    required this.busy,
    required this.onExport,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    return TactileCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(title: '学习数据管理', icon: Icons.sync),
          const SizedBox(height: 8),
          Text(
            '可导出到文件，换机时再导入。导入会与本机数据合并，不会覆盖较新的记录。旧版本导出的备份也能导入。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TactileButton(
                  label: '导出学习数据',
                  icon: Icons.upload_file,
                  style: TactileButtonStyle.secondary,
                  onPressed: busy ? null : onExport,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TactileButton(
                  label: '导入学习数据',
                  icon: Icons.download_for_offline,
                  style: TactileButtonStyle.secondary,
                  onPressed: busy ? null : onImport,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
