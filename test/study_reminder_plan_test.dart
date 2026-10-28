import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/services/study_reminder_plan.dart';

void main() {
  const hour = 20;
  const minute = 0;

  test('今天的提醒时间还没到，且已有卡片到期，今天发到期提醒', () {
    final now = DateTime(2026, 10, 28, 9);
    final slots = StudyReminderPlan.slots(
      dueAts: [DateTime(2026, 10, 28, 8)],
      hasUnseen: true,
      studiedToday: false,
      now: now,
      hour: hour,
      minute: minute,
    );

    expect(slots.first.fireAt, DateTime(2026, 10, 28, 20));
    expect(slots.first.body, StudyReminderPlan.dueBody);
    expect(slots.first.id, 20261028);
  });

  test('今天的提醒时间已过，到期卡片改到明天', () {
    final slots = StudyReminderPlan.slots(
      dueAts: [DateTime(2026, 10, 28, 8)],
      hasUnseen: false,
      studiedToday: true,
      now: DateTime(2026, 10, 28, 21),
      hour: hour,
      minute: minute,
    );

    expect(slots.first.fireAt, DateTime(2026, 10, 29, 20));
    expect(slots.first.body, StudyReminderPlan.dueBody);
  });

  test('没有到期卡片时，提醒学新的一组；今天学过则跳过今天', () {
    final slots = StudyReminderPlan.slots(
      dueAts: const [],
      hasUnseen: true,
      studiedToday: true,
      now: DateTime(2026, 10, 28, 9),
      hour: hour,
      minute: minute,
    );

    expect(slots.first.fireAt, DateTime(2026, 10, 29, 20));
    expect(slots.first.body, StudyReminderPlan.newBody);
    expect(
      slots.any((slot) => slot.fireAt == DateTime(2026, 10, 28, 20)),
      isFalse,
    );
  });

  test('今天学过但仍有卡片在提醒前到期，今天仍提醒复习', () {
    final slots = StudyReminderPlan.slots(
      dueAts: [DateTime(2026, 10, 28, 19, 30)],
      hasUnseen: true,
      studiedToday: true,
      now: DateTime(2026, 10, 28, 9),
      hour: hour,
      minute: minute,
    );

    expect(slots.first.body, StudyReminderPlan.dueBody);
    expect(slots.first.fireAt, DateTime(2026, 10, 28, 20));
  });

  test('提醒时刻早于当天到期时间时，不把这张卡算进当天', () {
    final slots = StudyReminderPlan.slots(
      dueAts: [DateTime(2026, 10, 28, 21)],
      hasUnseen: false,
      studiedToday: false,
      now: DateTime(2026, 10, 28, 9),
      hour: hour,
      minute: minute,
    );

    expect(slots.first.fireAt, DateTime(2026, 10, 29, 20));
  });

  test('下一次到期超出 14 天时，只补那一天', () {
    final slots = StudyReminderPlan.slots(
      dueAts: [DateTime(2026, 12, 20, 22)],
      hasUnseen: false,
      studiedToday: false,
      now: DateTime(2026, 10, 28, 9),
      hour: hour,
      minute: minute,
    );

    expect(slots, hasLength(1));
    expect(slots.single.fireAt, DateTime(2026, 12, 21, 20));
    expect(slots.single.body, StudyReminderPlan.dueBody);
  });

  test('14 天窗口里每天最多一条', () {
    final slots = StudyReminderPlan.slots(
      dueAts: const [],
      hasUnseen: true,
      studiedToday: false,
      now: DateTime(2026, 10, 28, 9),
      hour: hour,
      minute: minute,
    );

    expect(slots, hasLength(StudyReminderPlan.horizonDays));
    expect(slots.map((slot) => slot.id).toSet(), hasLength(slots.length));
  });

  test('最后一次复习落在今天就算今天学过', () {
    expect(
      StudyReminderPlan.reviewedOn([
        DateTime(2026, 10, 28, 7, 30),
      ], DateTime(2026, 10, 28, 21)),
      isTrue,
    );
    expect(
      StudyReminderPlan.reviewedOn([
        DateTime(2026, 10, 27, 23),
      ], DateTime(2026, 10, 28, 9)),
      isFalse,
    );
  });
}
