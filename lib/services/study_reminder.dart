import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/study_groups.dart';
import '../models/srs_card.dart';
import 'storage_service.dart';
import 'study_reminder_plan.dart';
import 'sync/sync_engine.dart';

/// 学习提醒的本机开关和时间。不参与同步，也不写入导出文件。
class StudyReminderSettings {
  final bool enabled;
  final int hour;
  final int minute;

  const StudyReminderSettings({
    required this.enabled,
    required this.hour,
    required this.minute,
  });

  static const defaults = StudyReminderSettings(
    enabled: false,
    hour: StudyReminderPlan.defaultHour,
    minute: StudyReminderPlan.defaultMinute,
  );

  StudyReminderSettings copyWith({bool? enabled, int? hour, int? minute}) {
    return StudyReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }
}

class StudyReminderPrefs {
  static const enabledKey = 'study_reminder_enabled';
  static const hourKey = 'study_reminder_hour';
  static const minuteKey = 'study_reminder_minute';

  static Future<StudyReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt(hourKey) ?? StudyReminderPlan.defaultHour;
    final minute = prefs.getInt(minuteKey) ?? StudyReminderPlan.defaultMinute;
    return StudyReminderSettings(
      enabled: prefs.getBool(enabledKey) ?? false,
      hour: hour.clamp(0, 23).toInt(),
      minute: minute.clamp(0, 59).toInt(),
    );
  }

  static Future<void> save(StudyReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, settings.enabled);
    await prefs.setInt(hourKey, settings.hour.clamp(0, 23).toInt());
    await prefs.setInt(minuteKey, settings.minute.clamp(0, 59).toInt());
  }
}

/// 把 [StudyReminderPlan] 登记成系统本地通知。不走 APNs，也不上传学习数据。
class StudyReminder {
  StudyReminder();

  static final StudyReminder instance = StudyReminder();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _listening = false;
  Timer? _pending;
  Future<void> _tail = Future<void>.value();
  int _ticket = 0;

  Future<void> initialize() async {
    if (_ready) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(await _localLocation());
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
      defaultPresentAlert: true,
      defaultPresentSound: true,
      defaultPresentBadge: false,
      defaultPresentBanner: true,
      defaultPresentList: true,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: darwin,
        macOS: darwin,
      ),
    );
    if (!_listening) {
      SyncEngine.dataVersion.addListener(noteCardsChanged);
      _listening = true;
    }
    _ready = true;
  }

  /// 答题、导入或清空之后调用。短时间里的连续改动合成一次重排。
  void noteCardsChanged() {
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 400), () {
      _pending = null;
      unawaited(refresh());
    });
  }

  /// 按当前卡片和开关，取消旧提醒并重新登记。关闭或没有权限时只取消。
  /// 连续触发会排队，后一次读到的卡片覆盖前一次。
  Future<void> refresh() {
    _pending?.cancel();
    _pending = null;
    final ticket = ++_ticket;
    final run = _tail.then((_) async {
      if (ticket != _ticket) return;
      await _refreshBody();
    });
    _tail = run.catchError((Object _) {});
    return run;
  }

  Future<void> _refreshBody() async {
    if (!_ready) return;
    try {
      final settings = await StudyReminderPrefs.load();
      if (!settings.enabled || !await isAllowed()) {
        await _plugin.cancelAll();
        return;
      }
      final now = DateTime.now();
      final cards = await StorageService.loadCards();
      final introduced = await StorageService.groupsIntroducedOn(now);
      final slots = StudyReminderPlan.slots(
        dueAts: cards.values.map((card) => card.dueAt),
        hasUnseen: StudyGroups.next(cards.keys.toSet()) != null,
        studiedToday:
            introduced.isNotEmpty ||
            StudyReminderPlan.reviewedOn(
              cards.values.map((card) => card.lastReviewedAt),
              now,
            ),
        now: now,
        hour: settings.hour,
        minute: settings.minute,
      );
      await _plugin.cancelAll();
      for (final slot in slots) {
        await _schedule(slot);
      }
    } catch (e, stack) {
      if (kDebugMode) {
        debugPrint('学习提醒更新失败: $e\n$stack');
      }
    }
  }

  /// 打开开关时调用。已经允许过就不会再弹系统框。
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              sound: true,
              badge: false,
            ) ??
            false;
      }
      final mac = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (mac != null) {
        return await mac.requestPermissions(
              alert: true,
              sound: true,
              badge: false,
            ) ??
            false;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('请求通知权限失败: $e');
      }
    }
    return false;
  }

  Future<bool> isAllowed() async {
    if (!_ready) return false;
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final options = await ios.checkPermissions();
        return options?.isEnabled ?? false;
      }
      final mac = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (mac != null) {
        final options = await mac.checkPermissions();
        return options?.isEnabled ?? false;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.areNotificationsEnabled() ?? false;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<void> _schedule(ReminderSlot slot) async {
    final fireAt = slot.fireAt.toLocal();
    try {
      await _plugin.zonedSchedule(
        id: slot.id,
        title: StudyReminderPlan.title,
        body: slot.body,
        scheduledDate: tz.TZDateTime(
          tz.local,
          fireAt.year,
          fireAt.month,
          fireAt.day,
          fireAt.hour,
          fireAt.minute,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'study_reminder',
            '学习提醒',
            channelDescription: '到点提醒复习，或学习新的一组',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: false,
            presentSound: true,
            presentBanner: true,
            presentList: true,
          ),
          macOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: false,
            presentSound: true,
            presentBanner: true,
            presentList: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('登记学习提醒失败: $e');
      }
    }
  }

  Future<tz.Location> _localLocation() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      return tz.getLocation(info.identifier);
    } catch (_) {
      return tz.getLocation('Asia/Shanghai');
    }
  }
}

/// 供界面显示下一次提醒，不碰系统通知。
List<ReminderSlot> previewReminderSlots({
  required Map<String, SrsCard> cards,
  required bool studiedToday,
  required StudyReminderSettings settings,
  required DateTime now,
}) {
  return StudyReminderPlan.slots(
    dueAts: cards.values.map((card) => card.dueAt),
    hasUnseen: StudyGroups.next(cards.keys.toSet()) != null,
    studiedToday: studiedToday,
    now: now,
    hour: settings.hour,
    minute: settings.minute,
  );
}

String formatReminderClock(int hour, int minute) {
  final h = hour.clamp(0, 23).toString().padLeft(2, '0');
  final m = minute.clamp(0, 59).toString().padLeft(2, '0');
  return '$h:$m';
}

/// 「今天 20:00」「明天 20:00」或「10月30日 20:00」。
String describeReminderSlot(ReminderSlot slot, DateTime now) {
  final local = now.toLocal();
  final today = DateTime(local.year, local.month, local.day);
  final fire = slot.fireAt.toLocal();
  final fireDay = DateTime(fire.year, fire.month, fire.day);
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  final clock = formatReminderClock(fire.hour, fire.minute);
  final when = fireDay == today
      ? '今天 $clock'
      : fireDay == tomorrow
      ? '明天 $clock'
      : '${fire.month}月${fire.day}日 $clock';
  return '下一次：$when，${slot.body}';
}
