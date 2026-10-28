/// 一条待发的本地提醒。文案不写张数，避免隔夜之后数字对不上。
class ReminderSlot {
  final DateTime fireAt;
  final String body;

  const ReminderSlot({required this.fireAt, required this.body});

  /// 同一天只发一条，用日期当天的数字当通知 id。
  int get id => fireAt.year * 10000 + fireAt.month * 100 + fireAt.day;
}

/// 纯函数：根据卡片到期时间和每天的提醒钟点，算出接下来要登记的通知。
class StudyReminderPlan {
  static const String title = '六爻入门速记';
  static const String dueBody = '今天有卡片到期';
  static const String newBody = '今天可以学一组新的';
  static const int horizonDays = 14;
  static const int defaultHour = 20;
  static const int defaultMinute = 0;

  /// [dueAts] 是已有卡片的到期时间。[hasUnseen] 表示目录里还有没学过的知识点。
  /// [studiedToday] 为真时，今天不再为「学一组新的」发提醒；到期卡片仍会提醒。
  /// 14 天内没有到期、也没有新组时，补一条下一次真正到期那天的提醒。
  static List<ReminderSlot> slots({
    required Iterable<DateTime> dueAts,
    required bool hasUnseen,
    required bool studiedToday,
    required DateTime now,
    required int hour,
    required int minute,
    int horizonDays = horizonDays,
  }) {
    final localNow = now.toLocal();
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final due = [for (final at in dueAts) at.toLocal()];
    final planned = <ReminderSlot>[];

    for (var offset = 0; offset < horizonDays; offset++) {
      final day = DateTime(today.year, today.month, today.day + offset);
      final fireAt = DateTime(day.year, day.month, day.day, hour, minute);
      if (!fireAt.isAfter(localNow)) continue;
      final hasDue = due.any((at) => !at.isAfter(fireAt));
      if (hasDue) {
        planned.add(ReminderSlot(fireAt: fireAt, body: dueBody));
      } else if (hasUnseen && !(studiedToday && _sameDay(day, today))) {
        planned.add(ReminderSlot(fireAt: fireAt, body: newBody));
      }
    }

    if (planned.isEmpty && !hasUnseen) {
      final upcoming = _nextDue(due, localNow);
      if (upcoming != null) {
        var fireAt = DateTime(
          upcoming.year,
          upcoming.month,
          upcoming.day,
          hour,
          minute,
        );
        if (fireAt.isBefore(upcoming)) {
          final nextDay = DateTime(
            upcoming.year,
            upcoming.month,
            upcoming.day + 1,
          );
          fireAt = DateTime(
            nextDay.year,
            nextDay.month,
            nextDay.day,
            hour,
            minute,
          );
        }
        if (fireAt.isAfter(localNow)) {
          planned.add(ReminderSlot(fireAt: fireAt, body: dueBody));
        }
      }
    }
    return planned;
  }

  /// 任意卡片的最后一次复习落在 [day] 这一本地日历日。
  static bool reviewedOn(Iterable<DateTime?> reviewedAts, DateTime day) {
    final local = day.toLocal();
    final target = DateTime(local.year, local.month, local.day);
    for (final at in reviewedAts) {
      if (at == null) continue;
      final reviewed = at.toLocal();
      if (_sameDay(
        DateTime(reviewed.year, reviewed.month, reviewed.day),
        target,
      )) {
        return true;
      }
    }
    return false;
  }

  static DateTime? _nextDue(List<DateTime> due, DateTime now) {
    DateTime? earliest;
    for (final at in due) {
      if (!at.isAfter(now)) continue;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    return earliest;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
