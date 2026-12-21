import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/lesson_path.dart';
import 'storage_service.dart';
import 'study_widget.dart';

/// iOS 桌面小组件的添加引导。系统不允许 App 代用户把组件放到桌面，
/// 所以只在合适时机弹出说明；关掉后最多再自动提醒一次。
class WidgetGuide {
  WidgetGuide._();

  static const autoCountKey = 'widget_guide_auto_count';
  static const lastAutoDayKey = 'widget_guide_last_auto_day';
  static const maxAutoShows = 2;

  /// 只在 iOS 出现。测试里可改成别的平台来核对入口是否隐藏。
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// 完成第一节课，或连胜已经到 2 天。
  static bool isEligible({
    required Set<String> completed,
    required int streak,
  }) {
    return completed.contains(LessonPath.lessons.first.id) || streak >= 2;
  }

  static Future<bool> shouldAutoShow({
    required Set<String> completed,
    required int streak,
    DateTime? now,
  }) async {
    if (!isSupported) return false;
    if (!isEligible(completed: completed, streak: streak)) return false;
    if (await StudyWidget.isInstalled()) return false;

    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(autoCountKey) ?? 0;
    if (count >= maxAutoShows) return false;
    if (count <= 0) return true;

    final today = StorageService.dayStamp(now ?? DateTime.now());
    return prefs.getString(lastAutoDayKey) != today;
  }

  static Future<void> markAutoShown({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(autoCountKey) ?? 0;
    await prefs.setInt(autoCountKey, count + 1);
    await prefs.setString(
      lastAutoDayKey,
      StorageService.dayStamp(now ?? DateTime.now()),
    );
  }
}
