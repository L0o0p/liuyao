import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_icon_service.dart';
import '../services/tip_jar.dart';
import '../theme/app_theme.dart';
import 'tactile.dart';

/// 茶寮熟客朱砂闲章：打赏 1~2 次盖「茶友」，3 次及以上盖「老茶客」。
class SupporterSealBadge extends StatelessWidget {
  const SupporterSealBadge({
    super.key,
    required this.tipCount,
    this.compact = false,
  });

  final int tipCount;
  final bool compact;

  static const _cinnabar = Color(0xFFB8332A);
  static const _ricePaper = Color(0xFFFFF7F2);

  @override
  Widget build(BuildContext context) {
    if (tipCount < 1) {
      return const SizedBox.shrink();
    }
    final label = tipCount >= 3 ? '老茶客' : '茶友';
    final outerRadius = compact ? 5.0 : 6.0;
    final innerRadius = compact ? 3.5 : 4.5;

    return Transform.rotate(
      angle: -0.05,
      child: Container(
        padding: const EdgeInsets.all(1.6),
        decoration: BoxDecoration(
          color: _ricePaper,
          borderRadius: BorderRadius.circular(outerRadius),
          border: Border.all(color: _cinnabar, width: compact ? 1.5 : 1.8),
          boxShadow: const [
            BoxShadow(color: Color(0x22B8332A), offset: Offset(0, 1.5)),
          ],
        ),
        child: Container(
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.0)
              : const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(innerRadius),
            border: Border.all(
              color: _cinnabar.withValues(alpha: 0.42),
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: _cinnabar,
              fontSize: compact ? 11.0 : 12.0,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showAppIconSheet(BuildContext context, {int? tipCount}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => AppIconSheet(tipCount: tipCount),
  );
}

class AppIconSheet extends StatefulWidget {
  const AppIconSheet({super.key, this.tipCount});

  final int? tipCount;

  @override
  State<AppIconSheet> createState() => _AppIconSheetState();
}

class _AppIconSheetState extends State<AppIconSheet> {
  static const _sheetBg = Color(0xFFFAF6EC);
  static const _handleColor = Color(0xFFD2C8B8);

  late int _tipCount = widget.tipCount ?? 0;
  String? _switchingId;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    TipLedger.changes.addListener(_syncCount);
    _init();
  }

  Future<void> _init() async {
    final storedCount = await TipLedger.count();
    await AppIconService.instance.refresh();
    if (!mounted) return;
    setState(() {
      if (storedCount > _tipCount) {
        _tipCount = storedCount;
      }
    });
  }

  Future<void> _syncCount() async {
    final storedCount = await TipLedger.count();
    if (!mounted) return;
    setState(() {
      _tipCount = storedCount;
    });
  }

  @override
  void dispose() {
    TipLedger.changes.removeListener(_syncCount);
    super.dispose();
  }

  Future<void> _handleSelect(AppIconOption option) async {
    if (_switchingId != null) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _switchingId = option.id;
      _errorMessage = null;
    });
    try {
      await AppIconService.instance.select(option, tipCount: _tipCount);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = '系统暂时无法更换图标，请稍后再试。';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _switchingId = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          decoration: BoxDecoration(
            color: _sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: const Border(
              top: BorderSide(color: AppColors.border, width: 2),
              left: BorderSide(color: AppColors.border, width: 2),
              right: BorderSide(color: AppColors.border, width: 2),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.2),
                offset: const Offset(0, -4),
                blurRadius: 20,
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
              child: ValueListenableBuilder<String>(
                valueListenable: AppIconService.instance.currentIconId,
                builder: (context, activeId, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: _handleColor,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '爻爻的桌面衣柜',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(color: scheme.primary),
                                ),
                                if (_tipCount >= 1)
                                  SupporterSealBadge(tipCount: _tipCount),
                              ],
                            ),
                          ),
                          if (_tipCount >= 1) ...[
                            const SizedBox(width: 8),
                            Text(
                              '已请 $_tipCount 杯',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: const Color(0xFF7B6552)),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '茶友专属谢礼，点选即可更换主屏幕图标',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF6E5A48),
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (
                        var row = 0;
                        row < appIconOptions.length;
                        row += 2
                      ) ...[
                        if (row > 0) const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _AppIconOptionTile(
                                option: appIconOptions[row],
                                isActive: appIconOptions[row].id == activeId,
                                isBusy: _switchingId == appIconOptions[row].id,
                                enabled:
                                    _switchingId == null &&
                                    appIconOptions[row].isUnlocked(
                                      tipCount: _tipCount,
                                    ),
                                onTap: () => _handleSelect(appIconOptions[row]),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: row + 1 < appIconOptions.length
                                  ? _AppIconOptionTile(
                                      option: appIconOptions[row + 1],
                                      isActive:
                                          appIconOptions[row + 1].id ==
                                          activeId,
                                      isBusy:
                                          _switchingId ==
                                          appIconOptions[row + 1].id,
                                      enabled:
                                          _switchingId == null &&
                                          appIconOptions[row + 1].isUnlocked(
                                            tipCount: _tipCount,
                                          ),
                                      onTap: () => _handleSelect(
                                        appIconOptions[row + 1],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ],
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.wrong),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppIconOptionTile extends StatelessWidget {
  const _AppIconOptionTile({
    required this.option,
    required this.isActive,
    required this.isBusy,
    required this.enabled,
    required this.onTap,
  });

  final AppIconOption option;
  final bool isActive;
  final bool isBusy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardColor = isActive ? AppColors.learningBg : AppColors.card;
    final borderColor = isActive
        ? AppColors.learningBorder
        : AppColors.border.withValues(alpha: 0.72);
    final shadowColor = isActive
        ? AppColors.learningShadow.withValues(alpha: 0.55)
        : AppColors.border.withValues(alpha: 0.18);

    return TactileCard(
      key: ValueKey('app_icon_option_${option.id}'),
      onTap: enabled ? onTap : null,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      radius: 20,
      depth: 3,
      color: cardColor,
      borderColor: borderColor,
      shadowColor: shadowColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.28),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: 0.12),
                      offset: const Offset(0, 2),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12.8),
                  child: Image.asset(
                    option.previewAsset,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.only(top: 4, right: 2),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (isActive)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: const ShapeDecoration(
                        color: Color(0xFFFFE5A3),
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: AppColors.learningBorder,
                            width: 1.4,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: AppColors.learningText,
                          ),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              '使用中',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: AppColors.learningText,
                                    fontSize: 10.5,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            option.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: isActive ? AppColors.learningText : scheme.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            option.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF7B6552)),
          ),
        ],
      ),
    );
  }
}
