import 'package:flutter/material.dart';

import '../services/review_planner.dart';
import '../services/study_ledger.dart';
import '../theme/app_theme.dart';
import 'coinny.dart';
import 'copper_coin.dart';
import 'tactile.dart';

/// 弹出久未打开时的「欢迎回归」零压力热身软弹层。
/// 打开时即写入当日已展示标记，确保同一天最多自动弹出一次。
/// 用户点击开始热身返回 `true`，选择先看地图或下滑关闭返回 `false`。
Future<bool> showWelcomeBackSheet(
  BuildContext context, {
  required int dueCount,
  required int warmupCount,
  int? inactiveDays,
}) async {
  await ReviewPlanner.markWelcomeShown(DateTime.now());
  if (!context.mounted) return false;

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _WelcomeBackSheet(
      dueCount: dueCount,
      warmupCount: warmupCount,
      inactiveDays: inactiveDays,
    ),
  );
  return result ?? false;
}

class _WelcomeBackSheet extends StatelessWidget {
  final int dueCount;
  final int warmupCount;
  final int? inactiveDays;

  const _WelcomeBackSheet({
    required this.dueCount,
    required this.warmupCount,
    this.inactiveDays,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = inactiveDays;
    final headline = days != null && days >= 3 ? '好久不见，欢迎回来！' : '欢迎回来！';
    const baseReward = CoinEconomy.reviewReward;
    const perfectTotal = CoinEconomy.reviewReward + CoinEconomy.perfectBonus;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.page,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: AppColors.border, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.border.withValues(alpha: 0.14),
            offset: const Offset(0, -4),
            blurRadius: 16,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const SpringEntry(
                child: Center(
                  child: Coinny(
                    size: 112,
                    mood: CoinnyMood.greet,
                    semanticLabel: 'Coinny 挥手欢迎',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(color: scheme.primary),
              ),
              const SizedBox(height: 8),
              Text(
                '有 $dueCount 个知识点到了温故时间。不用一口气做完，先花 1 分钟热身 $warmupCount 道题找回手感？',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TactileCard(
                color: AppColors.learningBg,
                borderColor: AppColors.border,
                radius: 18,
                depth: 3,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CopperCoinIcon(size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '完成热身可得 +$baseReward 铜钱（全对 +$perfectTotal）',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppColors.learningText),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TactileButton(
                label: '热身 $warmupCount 题',
                icon: Icons.play_arrow_rounded,
                large: true,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 10),
              TactileButton(
                label: '先看地图',
                style: TactileButtonStyle.secondary,
                large: true,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
