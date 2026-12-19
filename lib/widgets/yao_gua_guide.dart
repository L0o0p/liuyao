import 'package:flutter/material.dart';

import '../data/yao_gua.dart';
import '../theme/app_theme.dart';

/// 摇卦对照。铜钱正反面和从下往上的装爻顺序，用现有描边和芝士黄，不另起一套颜色。
class YaoGuaCoinList extends StatelessWidget {
  const YaoGuaCoinList({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < yaoGuaOutcomes.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _CoinRow(outcome: yaoGuaOutcomes[i]),
        ],
      ],
    );
  }
}

class YaoGuaOrderList extends StatelessWidget {
  const YaoGuaOrderList({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: ShapeDecoration(
              color: scheme.secondaryContainer,
              shape: StadiumBorder(
                side: BorderSide(
                  color: scheme.secondary.withValues(alpha: 0.35),
                ),
              ),
            ),
            child: Text(
              '从下往上装卦',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (var step = yaoLineNames.length; step >= 1; step--) ...[
          _OrderRow(index: step - 1),
          if (step > 1) const SizedBox(height: 6),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.15)),
          ),
          child: Text(
            '老变少不变。摇出老阳 ○ 变为阴爻，摇出老阴 ✕ 变为阳爻，少阳少阴保持原爻不变。',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _CoinRow extends StatelessWidget {
  final YaoGuaOutcome outcome;

  const _CoinRow({required this.outcome});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final moving = outcome.role == '动爻';
    final yangMoving = outcome.name == '老阳';
    final badgeBg = !moving
        ? scheme.surfaceContainer
        : yangMoving
        ? AppColors.wrongBg
        : scheme.tertiaryFixed;
    final badgeFg = !moving
        ? scheme.onSurfaceVariant
        : yangMoving
        ? AppColors.wrong
        : scheme.onTertiaryFixed;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.25),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      _Coin(back: i < outcome.backs),
                    ],
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        outcome.shortFace,
                        style: Theme.of(
                          context,
                        ).textTheme.labelLarge?.copyWith(color: scheme.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${outcome.balance} · ${outcome.change}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                outcome.name,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                decoration: ShapeDecoration(
                  color: badgeBg,
                  shape: StadiumBorder(
                    side: BorderSide(color: badgeFg.withValues(alpha: 0.35)),
                  ),
                ),
                child: Text(
                  outcome.role,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: badgeFg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.border, offset: Offset(0, 2)),
              ],
            ),
            child: Text(
              outcome.mark,
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
                fontSize: outcome.mark.length > 1 ? 13 : 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Coin extends StatelessWidget {
  final bool back;

  const _Coin({required this.back});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: back ? AppColors.honey : scheme.surfaceContainerHigh,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.border.withValues(alpha: 0.3),
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: back
          ? Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: AppColors.border),
              ),
            )
          : Text(
              '通',
              style: TextStyle(
                fontSize: 11,
                height: 1,
                fontWeight: FontWeight.w900,
                color: scheme.primary,
              ),
            ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  final int index;

  const _OrderRow({required this.index});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = index == 0;
    final name = first ? '${yaoLineNames[index]}（起卦根基）' : yaoLineNames[index];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: first
            ? scheme.tertiaryFixed.withValues(alpha: 0.55)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.border.withValues(alpha: first ? 0.4 : 0.15),
          width: first ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: first ? AppColors.honey : scheme.surfaceContainer,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.border.withValues(alpha: first ? 1 : 0.4),
              ),
            ),
            child: Text(
              '${index + 1}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            '第 ${index + 1} 次摇',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: first ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            first ? '最底层' : yaoLineNotes[index],
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: first ? scheme.primary : scheme.outline,
              fontWeight: first ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
