import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import 'study_ledger.dart';

/// 桌面小组件只读这一份快照：连胜天数、今天学没学、快照所属的日期。
/// 小组件自己不算连胜；跨过午夜后，若日期不是今天，就显示「今天还没学」。
class StudyWidget {
  StudyWidget._();

  static const appGroupId = 'group.com.loop.liuyao';
  static const iOSWidgetName = 'LiuyaoStreakWidget';
  static const streakKey = 'streak';
  static const studiedTodayKey = 'studiedToday';
  static const dayKey = 'day';

  /// 测试里关掉，避免碰到没有注册的插件通道。
  static bool enabled = true;

  /// 测试里直接给出是否已安装。为空时走 [HomeWidget.getInstalledWidgets]。
  @visibleForTesting
  static Future<bool> Function()? debugInstalledCheck;

  static final navigatorKey = GlobalKey<NavigatorState>();
  static StreamSubscription<Uri?>? _clicks;

  /// 点小组件打开 App 后回到地图。地图是唯一首页，清掉上面的页面即可。
  static void listenForOpenMap() {
    if (!enabled || kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    _clicks ??= HomeWidget.widgetClicked.listen(_openMap);
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_openMap).catchError((
      Object error,
    ) {
      debugPrint('小组件打开失败: $error');
    });
  }

  static void _openMap(Uri? uri) {
    if (uri == null) return;
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  static Future<void> publish(LedgerSnapshot snapshot, {DateTime? now}) async {
    if (!enabled || kIsWeb) return;
    final clock = now ?? DateTime.now();
    final day =
        '${clock.year.toString().padLeft(4, '0')}-'
        '${clock.month.toString().padLeft(2, '0')}-'
        '${clock.day.toString().padLeft(2, '0')}';
    try {
      await HomeWidget.setAppGroupId(
        appGroupId,
      ).timeout(const Duration(seconds: 2));
      await HomeWidget.saveWidgetData<int>(
        streakKey,
        snapshot.currentStreak,
      ).timeout(const Duration(seconds: 2));
      await HomeWidget.saveWidgetData<bool>(
        studiedTodayKey,
        snapshot.studiedToday,
      ).timeout(const Duration(seconds: 2));
      await HomeWidget.saveWidgetData<String>(
        dayKey,
        day,
      ).timeout(const Duration(seconds: 2));
      await HomeWidget.updateWidget(
        iOSName: iOSWidgetName,
      ).timeout(const Duration(seconds: 2));
    } catch (error) {
      debugPrint('小组件刷新失败: $error');
    }
  }

  static Future<void> publishCurrent({DateTime? now}) async {
    if (!enabled || kIsWeb) return;
    final clock = now ?? DateTime.now();
    final snapshot = await StudyLedger.load(now: clock, settle: true);
    await publish(snapshot, now: clock);
  }

  /// 桌面上是否已经有本应用的连胜小组件。查不到时当作还没装，引导仍可出现。
  static Future<bool> isInstalled() async {
    final override = debugInstalledCheck;
    if (override != null) return override();
    if (!enabled || kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return false;
    }
    try {
      await HomeWidget.setAppGroupId(
        appGroupId,
      ).timeout(const Duration(seconds: 2));
      final widgets = await HomeWidget.getInstalledWidgets().timeout(
        const Duration(seconds: 2),
      );
      return widgets.any((widget) => widget.iOSKind == iOSWidgetName);
    } catch (error) {
      debugPrint('小组件安装状态读取失败: $error');
      return false;
    }
  }
}
