import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'coinny.dart';
import 'tactile.dart';

/// 说明怎么把小组件加到桌面。iOS 不能代用户添加，所以只给步骤。
Future<void> showWidgetGuideSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _WidgetGuideSheet(),
  );
}

class _WidgetGuideSheet extends StatelessWidget {
  const _WidgetGuideSheet();

  static const _steps = ['长按桌面空白处', '点左上角加号', '搜「爻爻爻」', '选小号，加到桌面'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
                    semanticLabel: 'Coinny 挥手',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '把连胜放到桌面',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(color: scheme.primary),
              ),
              const SizedBox(height: 8),
              Text(
                '加上小组件后，不用打开 App 也能看到连胜和今天学了没有。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TactileCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    for (var i = 0; i < _steps.length; i++) ...[
                      _StepRow(index: i + 1, text: _steps[i]),
                      if (i != _steps.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TactileButton(
                label: '知道了',
                large: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final int index;
  final String text;

  const _StepRow({required this.index, required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.cheese,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          child: Text(
            '$index',
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: scheme.primary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
          ),
        ),
      ],
    );
  }
}
