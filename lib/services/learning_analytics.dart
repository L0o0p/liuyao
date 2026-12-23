import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 学习统计。默认关闭，同意后才记事件并上传。
class LearningAnalytics {
  LearningAnalytics({
    HttpClient Function()? httpClient,
    DateTime Function()? clock,
    String? baseUrl,
  }) : _httpClient = httpClient ?? HttpClient.new,
       _clock = clock ?? DateTime.now,
       baseUrl = baseUrl ?? configuredBaseUrl;

  static final LearningAnalytics instance = LearningAnalytics();

  /// 默认打线上。本机联调时用
  /// `--dart-define=LEARNING_ANALYTICS_BASE_URL=http://127.0.0.1:3000` 覆盖。
  static const String configuredBaseUrl = String.fromEnvironment(
    'LEARNING_ANALYTICS_BASE_URL',
    defaultValue: 'https://hexnote.loopshen.top',
  );

  static const String appVersion = String.fromEnvironment(
    'LEARNING_ANALYTICS_APP_VERSION',
    defaultValue: '1.0.3',
  );

  static const int consentCopyVersion = 1;
  static const Duration backgroundExitAfter = Duration(minutes: 30);
  static const int maxThinkingMs = 180000;

  static const String _seenKey = 'analytics_consent_seen';
  static const String _enabledKey = 'analytics_enabled';
  static const String _decidedAtKey = 'analytics_decided_at';
  static const String _copyVersionKey = 'analytics_copy_version';
  static const String _anonymousIdKey = 'analytics_anonymous_id';
  static const String _queueKey = 'analytics_event_queue';
  static const String _openSessionKey = 'analytics_open_session';
  static const String _pendingDeleteKey = 'analytics_pending_delete_id';

  /// 现有界面测试不走首次告知。正式运行保持 false。
  @visibleForTesting
  static bool skipConsentPrompt = false;

  final HttpClient Function() _httpClient;
  final DateTime Function() _clock;
  final String baseUrl;

  Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

  Future<bool> get consentSeen async =>
      (await _prefs()).getBool(_seenKey) ?? false;

  Future<bool> get enabled async =>
      (await _prefs()).getBool(_enabledKey) ?? false;

  Future<bool> shouldShowConsentPrompt() async {
    if (skipConsentPrompt) return false;
    return !(await consentSeen);
  }

  Future<void> accept() async {
    final prefs = await _prefs();
    await prefs.setBool(_seenKey, true);
    await prefs.setBool(_enabledKey, true);
    await prefs.setInt(_copyVersionKey, consentCopyVersion);
    await prefs.setString(_decidedAtKey, _clock().toIso8601String());
    await _ensureAnonymousId(prefs);
    unawaited(flush());
  }

  Future<void> decline() async {
    final prefs = await _prefs();
    await prefs.setBool(_seenKey, true);
    await prefs.setBool(_enabledKey, false);
    await prefs.setInt(_copyVersionKey, consentCopyVersion);
    await prefs.setString(_decidedAtKey, _clock().toIso8601String());
  }

  Future<void> setEnabled(bool value) async {
    if (value) {
      await accept();
      return;
    }
    await clearAndDisable();
  }

  /// 关闭统计、丢掉未上传队列，并请求删除服务器上的原始事件。
  Future<void> clearAndDisable() async {
    final prefs = await _prefs();
    final anonymousId = prefs.getString(_anonymousIdKey);
    await prefs.setBool(_seenKey, true);
    await prefs.setBool(_enabledKey, false);
    await prefs.setString(_decidedAtKey, _clock().toIso8601String());
    await prefs.remove(_queueKey);
    await prefs.remove(_openSessionKey);
    if (anonymousId != null && anonymousId.isNotEmpty) {
      await prefs.setString(_pendingDeleteKey, anonymousId);
      final deleted = await _deleteRemote(anonymousId);
      if (deleted) {
        await prefs.remove(_pendingDeleteKey);
        await prefs.remove(_anonymousIdKey);
      }
    } else {
      await prefs.remove(_anonymousIdKey);
    }
  }

  Future<void> startSession(AnalyticsSession session) async {
    if (!await enabled) return;
    final prefs = await _prefs();
    await prefs.setString(_openSessionKey, jsonEncode(session.toJson()));
    await enqueue({
      'event': 'session_start',
      'session_id': session.sessionId,
      'mode': session.mode,
      if (session.lessonId != null) 'lesson_id': session.lessonId,
      if (session.unitId != null) 'unit_id': session.unitId,
      if (session.stageId != null) 'stage_id': session.stageId,
      if (session.chapterId != null) 'chapter_id': session.chapterId,
      'planned_count': session.plannedCount,
    });
  }

  Future<void> recordAnswer({
    required AnalyticsSession session,
    required String questionType,
    required String itemKey,
    required Map<String, String> context,
    required bool correct,
    required String phase,
    required int position,
    required int thinkingMs,
    required bool openedTable,
  }) async {
    if (!await enabled) return;
    await enqueue({
      'event': 'question_answered',
      'session_id': session.sessionId,
      'mode': session.mode,
      if (session.lessonId != null) 'lesson_id': session.lessonId,
      'question_type': questionType,
      'item_key': itemKey,
      if (context.isNotEmpty) 'context': context,
      'correct': correct,
      'phase': phase,
      'position': position,
      'thinking_ms': thinkingMs.clamp(0, maxThinkingMs),
      'opened_table': openedTable,
    });
  }

  Future<void> endSession({
    required AnalyticsSession session,
    required String reason,
    required String screen,
    required int answered,
    required int correct,
    required int position,
    String? lastItemKey,
    String? lastQuestionType,
    bool? lastCorrect,
  }) async {
    if (!await enabled) return;
    final prefs = await _prefs();
    await prefs.remove(_openSessionKey);
    await enqueue({
      'event': 'session_end',
      'session_id': session.sessionId,
      'reason': reason,
      'screen': screen,
      'answered': answered,
      'correct': correct,
      'position': position,
      'last_item_key': ?lastItemKey,
      'last_question_type': ?lastQuestionType,
      'last_correct': ?lastCorrect,
    });
  }

  Future<void> markBackgrounded() async {
    final session = await openSession();
    if (session == null) return;
    session.backgroundedAt = _clock().toIso8601String();
    final prefs = await _prefs();
    await prefs.setString(_openSessionKey, jsonEncode(session.toJson()));
  }

  Future<void> resumeFromBackground() async {
    final session = await openSession();
    if (session == null) {
      await flush();
      return;
    }
    final paused = session.backgroundedAt == null
        ? null
        : DateTime.tryParse(session.backgroundedAt!);
    if (paused != null &&
        _clock().difference(paused) >= backgroundExitAfter) {
      await endSession(
        session: session,
        reason: 'background',
        screen: session.screen,
        answered: session.answered,
        correct: session.correct,
        position: session.position,
        lastItemKey: session.lastItemKey,
        lastQuestionType: session.lastQuestionType,
        lastCorrect: session.lastCorrect,
      );
    } else {
      session.backgroundedAt = null;
      final prefs = await _prefs();
      await prefs.setString(_openSessionKey, jsonEncode(session.toJson()));
    }
    await flush();
  }

  Future<void> recoverAbandonedSession() async {
    final session = await openSession();
    if (session == null) return;
    final paused = session.backgroundedAt == null
        ? null
        : DateTime.tryParse(session.backgroundedAt!);
    if (paused == null) return;
    if (_clock().difference(paused) < backgroundExitAfter) return;
    await endSession(
      session: session,
      reason: 'background',
      screen: session.screen,
      answered: session.answered,
      correct: session.correct,
      position: session.position,
      lastItemKey: session.lastItemKey,
      lastQuestionType: session.lastQuestionType,
      lastCorrect: session.lastCorrect,
    );
  }

  Future<void> updateOpenSession(AnalyticsSession session) async {
    if (!await enabled) return;
    final prefs = await _prefs();
    await prefs.setString(_openSessionKey, jsonEncode(session.toJson()));
  }

  Future<AnalyticsSession?> openSession() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_openSessionKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AnalyticsSession.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  Future<void> enqueue(Map<String, dynamic> event) async {
    if (!await enabled) return;
    final prefs = await _prefs();
    final anonymousId = await _ensureAnonymousId(prefs);
    final queued = _readQueue(prefs);
    queued.add({
      ...event,
      'event_id': randomUuid(),
      'anonymous_id': anonymousId,
      'occurred_at': _minuteStamp(_clock()),
      'app_version': appVersion,
    });
    await prefs.setString(_queueKey, jsonEncode(queued));
    unawaited(flush());
  }

  Future<void> flush() async {
    final prefs = await _prefs();
    final pendingDelete = prefs.getString(_pendingDeleteKey);
    if (pendingDelete != null && pendingDelete.isNotEmpty) {
      final deleted = await _deleteRemote(pendingDelete);
      if (deleted) {
        await prefs.remove(_pendingDeleteKey);
        if (prefs.getString(_anonymousIdKey) == pendingDelete) {
          await prefs.remove(_anonymousIdKey);
        }
      }
    }
    if (!await enabled) return;
    final anonymousId = prefs.getString(_anonymousIdKey);
    if (anonymousId == null) return;
    final queued = _readQueue(prefs);
    if (queued.isEmpty) return;

    final batch = queued.take(100).toList();
    final accepted = await _postEvents(anonymousId, batch);
    if (accepted.isEmpty) return;
    final remain = [
      for (final event in queued)
        if (!accepted.contains(event['event_id'])) event,
    ];
    await prefs.setString(_queueKey, jsonEncode(remain));
  }

  Future<List<Map<String, dynamic>>> queuedEvents() async {
    return _readQueue(await _prefs());
  }

  List<Map<String, dynamic>> _readQueue(SharedPreferences prefs) {
    final raw = prefs.getString(_queueKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return [
          for (final item in decoded)
            if (item is Map) Map<String, dynamic>.from(item),
        ];
      }
    } catch (_) {}
    return [];
  }

  Future<String> _ensureAnonymousId(SharedPreferences prefs) async {
    final existing = prefs.getString(_anonymousIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = randomUuid();
    await prefs.setString(_anonymousIdKey, created);
    return created;
  }

  Future<Set<String>> _postEvents(
    String anonymousId,
    List<Map<String, dynamic>> events,
  ) async {
    final uri = Uri.parse('$baseUrl/v1/learning-events');
    try {
      final client = _httpClient();
      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({'anonymous_id': anonymousId, 'events': events}),
      );
      final response = await request.close().timeout(const Duration(seconds: 8));
      final body = await utf8.decodeStream(response);
      client.close(force: true);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return {};
      }
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['accepted'] is List) {
        return {
          for (final id in decoded['accepted'] as List)
            if (id is String) id,
        };
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('学习统计上传失败: $error');
      }
    }
    return {};
  }

  Future<bool> _deleteRemote(String anonymousId) async {
    final uri = Uri.parse('$baseUrl/v1/learning-events/$anonymousId');
    try {
      final client = _httpClient();
      final request = await client.deleteUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 8));
      await response.drain<void>();
      client.close(force: true);
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('学习统计删除失败: $error');
      }
      return false;
    }
  }

  static String _minuteStamp(DateTime time) {
    final utc = time.toUtc();
    final minute = DateTime.utc(
      utc.year,
      utc.month,
      utc.day,
      utc.hour,
      utc.minute,
    );
    return minute.toIso8601String();
  }

  static String randomUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int value) => value.toRadixString(16).padLeft(2, '0');
    final text = bytes.map(hex).join();
    return '${text.substring(0, 8)}-${text.substring(8, 12)}-'
        '${text.substring(12, 16)}-${text.substring(16, 20)}-'
        '${text.substring(20)}';
  }
}

class AnalyticsSession {
  AnalyticsSession({
    required this.sessionId,
    required this.mode,
    required this.plannedCount,
    this.lessonId,
    this.unitId,
    this.stageId,
    this.chapterId,
    this.screen = 'question',
    this.answered = 0,
    this.correct = 0,
    this.position = 0,
    this.lastItemKey,
    this.lastQuestionType,
    this.lastCorrect,
    this.backgroundedAt,
  });

  final String sessionId;
  final String mode;
  final int plannedCount;
  final String? lessonId;
  final String? unitId;
  final String? stageId;
  final String? chapterId;
  String screen;
  int answered;
  int correct;
  int position;
  String? lastItemKey;
  String? lastQuestionType;
  bool? lastCorrect;
  String? backgroundedAt;

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'mode': mode,
    'plannedCount': plannedCount,
    'lessonId': lessonId,
    'unitId': unitId,
    'stageId': stageId,
    'chapterId': chapterId,
    'screen': screen,
    'answered': answered,
    'correct': correct,
    'position': position,
    'lastItemKey': lastItemKey,
    'lastQuestionType': lastQuestionType,
    'lastCorrect': lastCorrect,
    'backgroundedAt': backgroundedAt,
  };

  factory AnalyticsSession.fromJson(Map<String, dynamic> json) {
    return AnalyticsSession(
      sessionId: json['sessionId'] as String,
      mode: json['mode'] as String,
      plannedCount: json['plannedCount'] as int? ?? 0,
      lessonId: json['lessonId'] as String?,
      unitId: json['unitId'] as String?,
      stageId: json['stageId'] as String?,
      chapterId: json['chapterId'] as String?,
      screen: json['screen'] as String? ?? 'question',
      answered: json['answered'] as int? ?? 0,
      correct: json['correct'] as int? ?? 0,
      position: json['position'] as int? ?? 0,
      lastItemKey: json['lastItemKey'] as String?,
      lastQuestionType: json['lastQuestionType'] as String?,
      lastCorrect: json['lastCorrect'] as bool?,
      backgroundedAt: json['backgroundedAt'] as String?,
    );
  }
}

const analyticsContextKeys = {'riGan', 'riZhi', 'yaoZhi', 'monthZhi', 'gua'};

Map<String, String> analyticsContext(Map<String, String> context) {
  return {
    for (final entry in context.entries)
      if (analyticsContextKeys.contains(entry.key)) entry.key: entry.value,
  };
}
