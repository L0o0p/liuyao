import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/review_planner.dart';
import '../services/sfx_service.dart';
import '../services/storage_service.dart';
import '../services/study_ledger.dart';
import '../services/study_widget.dart';
import '../widgets/celebration_effects.dart';
import '../widgets/copper_coin.dart';
import '../widgets/tactile.dart';
import 'streak_celebration_screen.dart';
import 'study_session_screen.dart';

export '../services/study_ledger.dart' show ReviewSessionKind;

/// 启动一组定量切片的复习、回归热身或自由巩固会话。
/// 若当前没有可练的知识点则直接返回，不压入空白路由。
Future<void> startReviewSession(
  BuildContext context, {
  required ReviewSessionKind kind,
  List<String>? explicitKeys,
}) async {
  final batchKeys = await _resolveBatchKeys(
    kind: kind,
    explicitKeys: explicitKeys,
  );
  if (batchKeys.isEmpty || !context.mounted) return;

  await Navigator.of(
    context,
  ).push(_buildReviewSessionRoute(kind: kind, batchKeys: batchKeys));
}

Future<List<String>> _resolveBatchKeys({
  required ReviewSessionKind kind,
  List<String>? explicitKeys,
}) async {
  if (explicitKeys != null) {
    return explicitKeys
        .where((key) => key.isNotEmpty)
        .take(ReviewPlanner.dueBatchSize)
        .toList();
  }

  final cards = await StorageService.loadCards();
  final plan = ReviewPlanner.plan(cards: cards, now: DateTime.now());
  return switch (kind) {
    ReviewSessionKind.due => plan.dueBatchKeys,
    ReviewSessionKind.warmup =>
      plan.warmupKeys.isNotEmpty
          ? plan.warmupKeys
          : plan.practiceKeys.take(ReviewPlanner.warmupBatchSize).toList(),
    ReviewSessionKind.weak => plan.practiceKeys,
    ReviewSessionKind.practice => plan.practiceKeys,
  };
}

String _reviewSessionTitle(ReviewSessionKind kind) {
  return switch (kind) {
    ReviewSessionKind.due => '今日温故',
    ReviewSessionKind.warmup => '回归热身',
    ReviewSessionKind.weak => '弱点练习',
    ReviewSessionKind.practice => '巩固练习',
  };
}

MaterialPageRoute<void> _buildReviewSessionRoute({
  required ReviewSessionKind kind,
  List<String>? batchKeys,
}) {
  final title = _reviewSessionTitle(kind);
  return MaterialPageRoute<void>(
    builder: (context) => StudySessionScreen(
      title: title,
      analyticsMode: kind.name,
      showTeachingCards: false,
      loadItemKeys: () async =>
          batchKeys ?? await _resolveBatchKeys(kind: kind),
      onFinished: (result) async {
        final grant = await StudyLedger.recordReviewCompletion(
          kind: kind,
          answered: result.answered,
          correct: result.correct,
        );
        await StudyWidget.publishCurrent();
        final cardsAfter = await StorageService.loadCards();
        final remainingDueCount = ReviewPlanner.plan(
          cards: cardsAfter,
          now: DateTime.now(),
        ).totalDueCount;
        return ReviewCompleteScreen(
          kind: kind,
          result: result,
          grant: grant,
          remainingDueCount: remainingDueCount,
        );
      },
    ),
  );
}

/// 单组复习、热身或巩固结束后的庆祝结算页。
class ReviewCompleteScreen extends StatefulWidget {
  final ReviewSessionKind kind;
  final SessionResult result;
  final RewardGrant grant;
  final int remainingDueCount;

  const ReviewCompleteScreen({
    super.key,
    required this.kind,
    required this.result,
    required this.grant,
    required this.remainingDueCount,
  });

  @override
  State<ReviewCompleteScreen> createState() => _ReviewCompleteScreenState();
}

class _ReviewCompleteScreenState extends State<ReviewCompleteScreen> {
  final _coinSourceKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    SfxService.instance.playFanfare();
    HapticFeedback.mediumImpact();
  }

  (String, String) _copy() {
    final remaining = widget.remainingDueCount;
    return switch (widget.kind) {
      ReviewSessionKind.warmup => (
        '热身完成，手感回来了！',
        remaining > 0
            ? '还剩 $remaining 条到期知识点，可以趁热再来一组，也可以先回地图。'
            : '到期知识点已经顺手清完啦！',
      ),
      ReviewSessionKind.due => (
        '温故完成',
        remaining > 0
            ? '本组已巩固，还有 $remaining 条到期知识点待温故。'
            : '今日到期知识点已全部清完！',
      ),
      ReviewSessionKind.weak => ('弱点练习完成', '常错的知识点又扎实了一分。'),
      ReviewSessionKind.practice => ('巩固练习完成', '熟能生巧，卦象规则越练越顺。'),
    };
  }

  void _finish(BuildContext context) {
    SfxService.instance.playTap();
    if (widget.grant.streakExtended) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => StreakCelebrationScreen(grant: widget.grant),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final (headline, subtitle) = _copy();
    final isPerfect =
        widget.result.answered > 0 &&
        widget.result.correct >= widget.result.answered;
    final canContinueDue =
        widget.remainingDueCount > 0 &&
        (widget.kind == ReviewSessionKind.due ||
            widget.kind == ReviewSessionKind.warmup);

    return TwoStageCelebrationLayout(
      headline: headline,
      subtitle: subtitle,
      intense: isPerfect,
      coinGrant: widget.grant,
      coinSourceKey: _coinSourceKey,
      bodyCards: [
        CelebrationStatsRow(result: widget.result),
        CoinRewardCard(
          grant: widget.grant,
          coinAnchorKey: _coinSourceKey,
          playClinks: false,
        ),
      ],
      bottomBar: canContinueDue
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TactileButton(
                  label: '再来一组（剩 ${widget.remainingDueCount} 条）',
                  icon: Icons.replay_rounded,
                  style: TactileButtonStyle.secondary,
                  large: true,
                  onPressed: () {
                    SfxService.instance.playTap();
                    Navigator.of(context).pushReplacement(
                      _buildReviewSessionRoute(kind: ReviewSessionKind.due),
                    );
                  },
                ),
                const SizedBox(height: 10),
                TactileButton(
                  label: '回地图',
                  trailingIcon: Icons.arrow_forward,
                  large: true,
                  onPressed: () => _finish(context),
                ),
              ],
            )
          : TactileButton(
              label: '继续',
              trailingIcon: Icons.arrow_forward,
              large: true,
              onPressed: () => _finish(context),
            ),
    );
  }
}
