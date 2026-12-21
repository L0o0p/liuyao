import 'package:flutter/material.dart';

import '../services/tip_jar.dart';
import '../theme/app_theme.dart';
import 'coinny.dart';
import 'tactile.dart';

Future<void> showTipJarSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const TipJarSheet(),
  );
}

class TipJarSheet extends StatefulWidget {
  const TipJarSheet({super.key, this.checkout});

  final TipCheckout? checkout;

  @override
  State<TipJarSheet> createState() => _TipJarSheetState();
}

class _TipJarSheetState extends State<TipJarSheet> {
  late final TipCheckout _checkout = widget.checkout ?? TipCheckout();
  late final bool _ownsCheckout = widget.checkout == null;

  @override
  void initState() {
    super.initState();
    _checkout.addListener(_onCheckout);
    _checkout.start();
  }

  void _onCheckout() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _checkout.removeListener(_onCheckout);
    if (_ownsCheckout) _checkout.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final thanks = _checkout.phase == TipPurchasePhase.thanks;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border, width: 2),
          boxShadow: const [
            BoxShadow(color: AppColors.border, offset: Offset(0, 4)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: thanks ? _thanks(context) : _offers(context, scheme),
        ),
      ),
    );
  }

  Widget _thanks(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Coinny(
          size: 120,
          mood: CoinnyMood.greet,
          autoReplay: false,
          semanticLabel: 'Coinny 挥手道谢',
        ),
        const SizedBox(height: 8),
        Text(
          '谢谢你，爻爻记住了',
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        TactileCard(
          onTap: () => Navigator.of(context).pop(),
          padding: const EdgeInsets.symmetric(vertical: 12),
          color: AppColors.cheese,
          borderColor: AppColors.border,
          shadowColor: AppColors.shadow,
          child: Center(
            child: Text('好', style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
      ],
    );
  }

  Widget _offers(BuildContext context, ColorScheme scheme) {
    final busy = _checkout.phase == TipPurchasePhase.purchasing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('请爻爻喝杯茶', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('随意就好，不影响任何学习内容。', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < _checkout.products.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _TipOptionCard(
                  product: _checkout.products[i],
                  enabled: !busy,
                  onTap: () => _checkout.buy(_checkout.products[i]),
                ),
              ),
            ],
          ],
        ),
        if (_checkout.message != null) ...[
          const SizedBox(height: 10),
          Text(
            _checkout.message!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _checkout.phase == TipPurchasePhase.failed
                  ? AppColors.wrong
                  : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _TipOptionCard extends StatelessWidget {
  const _TipOptionCard({
    required this.product,
    required this.enabled,
    required this.onTap,
  });

  final TipProduct product;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactileCard(
      onTap: enabled ? onTap : null,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      color: AppColors.learningBg,
      borderColor: AppColors.learningBorder,
      shadowColor: AppColors.learningShadow,
      radius: 16,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Image.asset(
              product.offer.assetPath,
              fit: BoxFit.contain,
              semanticLabel: product.offer.line,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            product.offer.line,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: AppColors.learningText),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            product.price,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.learningBorder,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
