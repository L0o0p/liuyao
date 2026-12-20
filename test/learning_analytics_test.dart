import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao/services/learning_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LearningAnalytics.skipConsentPrompt = false;
  });

  test('默认关闭，拒绝后不记事件', () async {
    final analytics = LearningAnalytics(
      baseUrl: 'http://127.0.0.1:9',
      clock: () => DateTime.utc(2026, 12, 21, 0, 41),
    );
    expect(await analytics.enabled, isFalse);
    expect(await analytics.shouldShowConsentPrompt(), isTrue);

    await analytics.decline();
    expect(await analytics.enabled, isFalse);
    expect(await analytics.shouldShowConsentPrompt(), isFalse);

    await analytics.startSession(
      AnalyticsSession(
        sessionId: LearningAnalytics.randomUuid(),
        mode: 'lesson',
        plannedCount: 12,
        lessonId: 'wuxing_sheng',
      ),
    );
    expect(await analytics.queuedEvents(), isEmpty);
  });

  test('同意后才把事件放进队列，清除后队列为空', () async {
    final analytics = LearningAnalytics(
      baseUrl: 'http://127.0.0.1:9',
      clock: () => DateTime.utc(2026, 12, 21, 0, 41, 33),
    );
    await analytics.accept();
    final session = AnalyticsSession(
      sessionId: LearningAnalytics.randomUuid(),
      mode: 'lesson',
      plannedCount: 12,
      lessonId: 'wuxing_sheng',
    );
    await analytics.startSession(session);
    await analytics.recordAnswer(
      session: session,
      questionType: 'wuxing_sheng',
      itemKey: 'wuxing_sheng:木',
      context: const {},
      correct: false,
      phase: 'first',
      position: 1,
      thinkingMs: 900,
      openedTable: false,
    );

    final queued = await analytics.queuedEvents();
    expect(queued, hasLength(2));
    expect(queued.first['event'], 'session_start');
    expect(queued.last['occurred_at'], '2026-12-21T00:41:00.000Z');
    expect(queued.last.containsKey('question_text'), isFalse);

    await analytics.clearAndDisable();
    expect(await analytics.enabled, isFalse);
    expect(await analytics.queuedEvents(), isEmpty);
  });
}
