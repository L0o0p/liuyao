import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/chapters.dart';
import '../data/knowledge_catalog.dart';
import '../data/lesson_path.dart';
import '../models/srs_card.dart';
import '../services/app_icon_service.dart';
import '../services/learning_analytics.dart';
import '../services/sfx_service.dart';
import '../services/storage_service.dart';
import '../services/study_reminder.dart';
import '../services/study_reminder_plan.dart';
import '../services/sync/sync_engine.dart';
import '../services/tip_jar.dart';
import '../services/widget_guide.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon_sheet.dart';
import '../widgets/tactile.dart';
import '../widgets/tip_jar_sheet.dart';
import '../widgets/widget_guide_sheet.dart';
import 'review_flow.dart';

/// 从地图右上角进入：学完进度、薄弱点、提醒和数据。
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
  bool _analyticsEnabled = false;
  bool _analyticsBusy = false;
  int _tipCount = 0;
  StudyReminderSettings _reminder = StudyReminderSettings.defaults;

  @override
  void initState() {
    super.initState();
    SyncEngine.dataVersion.addListener(_load);
    TipLedger.changes.addListener(_onTipLedgerChanged);
    AppIconService.instance.currentIconId.addListener(_onAppIconChanged);
    _load();
  }

  @override
  void dispose() {
    SyncEngine.dataVersion.removeListener(_load);
    TipLedger.changes.removeListener(_onTipLedgerChanged);
    AppIconService.instance.currentIconId.removeListener(_onAppIconChanged);
    super.dispose();
  }

  Future<void> _onTipLedgerChanged() async {
    final count = await TipLedger.count();
    if (!mounted) return;
    setState(() {
      _tipCount = count;
    });
  }

  void _onAppIconChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final cards = await StorageService.loadCards();
    final completed = await StorageService.loadCompletedLessons();
    final introduced = await StorageService.groupsIntroducedOn(now);
    final reminder = await StudyReminderPrefs.load();
    final analyticsEnabled = await LearningAnalytics.instance.enabled;
    final tipCount = await TipLedger.count();
    unawaited(
      AppIconService.instance.refresh().then((_) {
        if (mounted) setState(() {});
      }),
    );
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _completed = completed;
      _reminder = reminder;
      _analyticsEnabled = analyticsEnabled;
      _tipCount = tipCount;
      _studiedToday =
          introduced.isNotEmpty ||
          StudyReminderPlan.reviewedOn(
            cards.values.map((card) => card.lastReviewedAt),
            now,
          );
      _loading = false;
    });
  }

  Future<void> _setAnalyticsEnabled(bool enabled) async {
    if (_analyticsBusy) return;
    setState(() {
      _analyticsBusy = true;
    });
    try {
      await LearningAnalytics.instance.setEnabled(enabled);
      if (!mounted) return;
      setState(() {
        _analyticsEnabled = enabled;
      });
    } finally {
      if (mounted) {
        setState(() {
          _analyticsBusy = false;
        });
      }
    }
  }

  Future<void> _clearAnalytics() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除统计记录'),
        content: const Text(
          '会删掉这台设备上还没发出的记录，并请求删除服务器上这个随机编号下的记录。学习进度、复习卡片、连胜都还在。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await LearningAnalytics.instance.clearAndDisable();
    if (!mounted) return;
    setState(() {
      _analyticsEnabled = false;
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
    await startReviewSession(
      context,
      kind: ReviewSessionKind.weak,
      explicitKeys: keys,
    );
    if (mounted) await _load();
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空全部卡片'),
        content: const Text('复习记录和课程进度都会清掉，知识点变成未学，地图上的课重新锁定。'),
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
    final weak = _weakPoints();
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    // 平板横屏单栏时下半部分卡片要滚动才看得到，改成左右两栏。
    final twoColumns =
        isTabletWindow(context) &&
        size.width > size.height &&
        size.width >= 1000;
    final page = SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
            child: Row(
              children: [
                RoundIconButton(
                  icon: Icons.arrow_back,
                  tooltip: '返回',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 4),
                Text(
                  '我的',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(color: scheme.primary),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _buildCards(context, weak, twoColumns: twoColumns),
          ),
        ],
      ),
    );
    return Scaffold(
      body: AppBackground(
        constrainContent: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: twoColumns ? 1120 : AppContent.maxWidth,
            ),
            child: page,
          ),
        ),
      ),
    );
  }

  Widget _buildCards(
    BuildContext context,
    List<_WeakItem> weak, {
    required bool twoColumns,
  }) {
    final progress = <Widget>[
      _MilestonesCard(completed: _completed),
      const SizedBox(height: 16),
      _WeakPointsCard(
        items: weak,
        onPractice: () => _practiceWeak([for (final w in weak) w.key]),
      ),
    ];
    final settings = <Widget>[
      _SettingsCard(
        reminder: _reminder,
        cards: _cards,
        studiedToday: _studiedToday,
        reminderBusy: _reminderBusy,
        transferring: _transferring,
        onReminderEnabled: _setReminderEnabled,
        onPickTime: _pickReminderTime,
        onExport: _exportLearningData,
        onImport: _importLearningData,
        analyticsEnabled: _analyticsEnabled,
        analyticsBusy: _analyticsBusy,
        onAnalyticsEnabled: _setAnalyticsEnabled,
        onClearAnalytics: _clearAnalytics,
      ),
      const SizedBox(height: 8),
      Center(
        child: TextButton(
          onPressed: _clearAll,
          style: TextButton.styleFrom(foregroundColor: AppColors.wrong),
          child: const Text('清空全部卡片'),
        ),
      ),
      const SizedBox(height: 16),
      _TipJarCard(tipCount: _tipCount, onTap: _openTipJar),
    ];
    final padding = EdgeInsets.fromLTRB(
      20,
      12,
      20,
      16 + MediaQuery.paddingOf(context).bottom,
    );
    if (!twoColumns) {
      return ListView(
        padding: padding,
        children: [...progress, const SizedBox(height: 16), ...settings],
      );
    }
    return SingleChildScrollView(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: progress,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: settings,
            ),
          ),
        ],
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

  Future<void> _openTipJar() async {
    await showTipJarSheet(context);
    if (mounted) await _load();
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

/// 学完了多少课，以及三个阶段各走完几个单元。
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
    return TactileCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('里程碑', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$doneLessons',
                style: Theme.of(
                  context,
                ).textTheme.headlineLarge?.copyWith(color: scheme.primary),
              ),
              Text(
                ' / $totalLessons 课',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: scheme.outline),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            current == null
                ? '入门路径已经走完'
                : '下一课 · ${LessonPath.unitOf(current).title}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          for (final stage in ChapterStages.all) ...[
            _StageLine(stage: stage, completed: completed),
            if (stage != ChapterStages.all.last) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _StageLine extends StatelessWidget {
  final ChapterStage stage;
  final Set<String> completed;

  const _StageLine({required this.stage, required this.completed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final units = LessonPath.unitsOfStage(stage.id);
    final done = units.where((unit) => unit.isCompleted(completed)).length;
    final fill = _stageFill(stage.id);
    final ratio = units.isEmpty ? 0.0 : done / units.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                stage.title,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            Text(
              '$done/${units.length}',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.outline),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TactileProgressBar(value: ratio, color: fill, height: 14),
      ],
    );
  }
}

Color _stageFill(String stageId) {
  return switch (stageId) {
    'symbols' => AppColors.stageSymbols,
    'casting' => AppColors.stageCasting,
    _ => AppColors.stageReading,
  };
}

/// 答错最多的几条，可直接去练。
class _WeakPointsCard extends StatelessWidget {
  final List<_WeakItem> items;
  final VoidCallback onPractice;

  const _WeakPointsCard({required this.items, required this.onPractice});

  @override
  Widget build(BuildContext context) {
    return TactileCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('薄弱点', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text(
              '还没有答错记录。做几课后，最常错的几条会出现在这里。',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            for (final item in items) ...[
              _WeakRow(item: item),
              if (item != items.last) const SizedBox(height: 12),
            ],
            const SizedBox(height: 16),
            TactileButton(
              label: '去练这些',
              icon: Icons.fitness_center,
              trailingIcon: Icons.arrow_forward,
              large: true,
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
              Text(
                item.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
              ),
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
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            '错 ${item.lapses} 次',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: AppColors.wrong),
          ),
        ),
      ],
    );
  }
}

/// 提醒、导出、导入收在一张卡里。
class _SettingsCard extends StatelessWidget {
  final StudyReminderSettings reminder;
  final Map<String, SrsCard> cards;
  final bool studiedToday;
  final bool reminderBusy;
  final bool transferring;
  final ValueChanged<bool> onReminderEnabled;
  final VoidCallback onPickTime;
  final VoidCallback onExport;
  final VoidCallback onImport;
  final bool analyticsEnabled;
  final bool analyticsBusy;
  final ValueChanged<bool> onAnalyticsEnabled;
  final VoidCallback onClearAnalytics;

  const _SettingsCard({
    required this.reminder,
    required this.cards,
    required this.studiedToday,
    required this.reminderBusy,
    required this.transferring,
    required this.onReminderEnabled,
    required this.onPickTime,
    required this.onExport,
    required this.onImport,
    required this.analyticsEnabled,
    required this.analyticsBusy,
    required this.onAnalyticsEnabled,
    required this.onClearAnalytics,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final slots = reminder.enabled
        ? previewReminderSlots(
            cards: cards,
            studiedToday: studiedToday,
            settings: reminder,
            now: now,
          )
        : const <ReminderSlot>[];
    final status = reminder.enabled
        ? (slots.isEmpty
              ? '接下来没有需要提醒的复习。'
              : describeReminderSlot(slots.first, now))
        : '到点提醒复习，只登记在这台设备上。';
    return TactileCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '学习提醒',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        status,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: reminder.enabled,
                  activeTrackColor: AppColors.masteredBar,
                  onChanged: reminderBusy ? null : onReminderEnabled,
                ),
              ],
            ),
          ),
          _SettingsRow(
            icon: Icons.schedule,
            label: '提醒时间',
            trailing: formatReminderClock(reminder.hour, reminder.minute),
            onTap: reminderBusy ? null : onPickTime,
          ),
          const _Hairline(),
          ValueListenableBuilder<bool>(
            valueListenable: SfxService.instance.enabled,
            builder: (context, sfxEnabled, _) {
              final scheme = Theme.of(context).colorScheme;
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.volume_up_outlined,
                      size: 20,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '互动音效',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: sfxEnabled,
                      activeTrackColor: AppColors.masteredBar,
                      onChanged: (val) => SfxService.instance.setEnabled(val),
                    ),
                  ],
                ),
              );
            },
          ),
          if (WidgetGuide.isSupported) ...[
            const _Hairline(),
            _SettingsRow(
              icon: Icons.widgets_outlined,
              label: '添加桌面小组件',
              onTap: () => showWidgetGuideSheet(context),
            ),
          ],
          const _Hairline(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
            child: Row(
              children: [
                Icon(
                  Icons.insights_outlined,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '参与匿名学习统计',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        '只用来看大家卡在哪里。关闭后不再记录，也不再上传。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: analyticsEnabled,
                  activeTrackColor: AppColors.masteredBar,
                  onChanged: analyticsBusy ? null : onAnalyticsEnabled,
                ),
              ],
            ),
          ),
          const _Hairline(),
          _SettingsRow(
            icon: Icons.delete_outline,
            label: '清除统计记录',
            onTap: analyticsBusy ? null : onClearAnalytics,
          ),
          const _Hairline(),
          _SettingsRow(
            icon: Icons.upload_outlined,
            label: '导出学习数据',
            onTap: transferring ? null : onExport,
          ),
          const _Hairline(),
          _SettingsRow(
            icon: Icons.download_outlined,
            label: '导入学习数据',
            onTap: transferring ? null : onImport,
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailing;
  final VoidCallback? onTap;

  const _SettingsRow({
    required this.icon,
    required this.label,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: scheme.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 打赏入口。不解锁学习内容，也不和宝石、连胜挂钩；熟客可展示印章并更换致谢桌面图标。
class _TipJarCard extends StatelessWidget {
  const _TipJarCard({required this.tipCount, required this.onTap});

  final int tipCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (tipCount <= 0) {
      return TactileCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        color: AppColors.learningBg,
        borderColor: AppColors.learningBorder,
        shadowColor: AppColors.learningShadow,
        radius: 18,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '请爻爻喝杯茶',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.learningText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '打赏支持作者，予以鼓励',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.learningText,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.local_cafe_outlined,
              color: AppColors.learningBorder,
            ),
          ],
        ),
      );
    }

    final showIconRow = AppIconService.instance.isSupported;
    final currentOption = AppIconService.instance.currentOption;
    final topContent = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      '请爻爻喝杯茶',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.learningText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SupporterSealBadge(tipCount: tipCount, compact: true),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '爻爻记着这 $tipCount 杯茶呢 · 谢谢款待',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.learningText),
              ),
            ],
          ),
        ),
        const Icon(Icons.local_cafe_outlined, color: AppColors.learningBorder),
      ],
    );

    if (!showIconRow) {
      return TactileCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        color: AppColors.learningBg,
        borderColor: AppColors.learningBorder,
        shadowColor: AppColors.learningShadow,
        radius: 18,
        child: topContent,
      );
    }

    return TactileCard(
      padding: EdgeInsets.zero,
      clip: true,
      color: AppColors.learningBg,
      borderColor: AppColors.learningBorder,
      shadowColor: AppColors.learningShadow,
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: topContent,
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            indent: 16,
            endIndent: 16,
            color: AppColors.learningBorder.withValues(alpha: 0.25),
          ),
          GestureDetector(
            key: const ValueKey('mine_app_icon_row'),
            behavior: HitTestBehavior.opaque,
            onTap: () => showAppIconSheet(context, tipCount: tipCount),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.learningBorder.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Image.asset(
                        currentOption.previewAsset,
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '桌面图标 · ${currentOption.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.learningText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '换衣裳',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.learningText,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.learningBorder,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 20,
      endIndent: 20,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}
