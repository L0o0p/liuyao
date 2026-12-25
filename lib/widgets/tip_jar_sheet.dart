import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_icon_service.dart';
import '../services/sfx_service.dart';
import '../services/tip_jar.dart';
import '../theme/app_theme.dart';
import 'app_icon_sheet.dart';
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
  static const _sheetBg = Color(0xFFFAF6EC);
  static const _handleColor = Color(0xFFD2C8B8);
  static const _bubbleHoldDuration = Duration(milliseconds: 1700);
  static const _surrenderLine = '…您说是啥就是啥';
  static const _maxCorrectionsBeforeSurrender = 3;

  late final TipCheckout _checkout = widget.checkout ?? TipCheckout();
  late final bool _ownsCheckout = widget.checkout == null;

  /// 默认指向中间那只杯子（复刻「我要这个中杯」名场面）。
  int _selectedIndex = 1;

  /// 店员爻爻左上角临时纠正气泡：短暂停留后自动淡出，切满次数后放弃纠正并封口。
  String? _activeBaristaText;
  Timer? _bubbleTimer;
  int _switchCount = 0;
  bool _baristaGaveUp = false;
  bool _userSwitched = false;
  late TipPurchasePhase _lastPhase = _checkout.phase;

  @override
  void initState() {
    super.initState();
    _lastPhase = _checkout.phase;
    _checkout.addListener(_onCheckout);
    _checkout.start();
    _initOpeningBubble();
    AppIconService.instance.refresh().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _initOpeningBubble() async {
    final count = await TipLedger.count();
    if (!mounted ||
        _userSwitched ||
        _checkout.phase == TipPurchasePhase.thanks) {
      return;
    }
    if (count == 0) {
      final idx = _selectedIndex.clamp(0, _checkout.products.length - 1);
      _showBaristaBubble(_checkout.products[idx].offer.baristaLine);
    } else if (count >= 3) {
      _showBaristaBubble('老主顾来啦，快请坐');
    } else {
      _showBaristaBubble('熟客来啦，今天喝点啥');
    }
  }

  void _showBaristaBubble(String line) {
    _bubbleTimer?.cancel();
    setState(() => _activeBaristaText = line);
    _bubbleTimer = Timer(_bubbleHoldDuration, () {
      if (mounted) {
        setState(() => _activeBaristaText = null);
      }
    });
  }

  void _handleSelectCup(int index) {
    if (_selectedIndex == index) return;
    _userSwitched = true;
    if (_baristaGaveUp) {
      _bubbleTimer?.cancel();
      setState(() {
        _selectedIndex = index;
        _activeBaristaText = null;
      });
      return;
    }

    _switchCount += 1;
    if (_switchCount > _maxCorrectionsBeforeSurrender) {
      _baristaGaveUp = true;
      setState(() => _selectedIndex = index);
      _showBaristaBubble(_surrenderLine);
      return;
    }

    setState(() => _selectedIndex = index);
    _showBaristaBubble(_checkout.products[index].offer.baristaLine);
  }

  void _onCheckout() {
    final currentPhase = _checkout.phase;
    final enteredThanks =
        _lastPhase != TipPurchasePhase.thanks &&
        currentPhase == TipPurchasePhase.thanks;
    _lastPhase = currentPhase;
    if (enteredThanks) {
      SfxService.instance.playCoin(rate: 1.12, volume: 0.7);
      unawaited(HapticFeedback.mediumImpact());
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: _handleColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 10),
                if (thanks)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    child: _thanks(context),
                  )
                else
                  _offers(context, scheme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thanks(BuildContext context) {
    final supporterIcons = [
      for (final option in appIconOptions)
        if (option.unlockRule == IconUnlockRule.tipSupporter) option,
    ];
    final canPickIcon = AppIconService.instance.isSupported;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: Coinny(
            size: 112,
            mood: CoinnyMood.celebrate,
            autoReplay: false,
            semanticLabel: 'Coinny 挥手道谢',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Text(
              '谢谢你，爻爻记住了',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            SupporterSealBadge(tipCount: _checkout.tipCount),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.learningBorder.withValues(alpha: 0.6),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.border.withValues(alpha: 0.08),
                offset: const Offset(0, 3),
                blurRadius: 8,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '茶寮回礼',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.learningText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < supporterIcons.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.border.withValues(alpha: 0.28),
                          width: 1.1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10.9),
                        child: Image.asset(
                          supporterIcons[i].previewAsset,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '无以为报，送你几身我的桌面新衣裳。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF5A3E28),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (canPickIcon) ...[
          TactileCard(
            onTap: () =>
                showAppIconSheet(context, tipCount: _checkout.tipCount),
            padding: const EdgeInsets.symmetric(vertical: 12),
            color: AppColors.cheese,
            borderColor: AppColors.border,
            shadowColor: AppColors.shadow,
            child: Center(
              child: Text(
                '挑个桌面图标',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TactileCard(
            onTap: () => Navigator.of(context).pop(),
            padding: const EdgeInsets.symmetric(vertical: 11),
            color: AppColors.card,
            borderColor: AppColors.border,
            shadowColor: AppColors.border.withValues(alpha: 0.28),
            child: Center(
              child: Text('好', style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
        ] else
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
    final products = _checkout.products;
    final selectedIndex = _selectedIndex.clamp(0, products.length - 1);
    final selected = products[selectedIndex];
    final busy = _checkout.phase == TipPurchasePhase.purchasing;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _CafeCounterStage(
            products: products,
            selectedIndex: selectedIndex,
            baristaBubbleText: _activeBaristaText,
            enabled: !busy,
            onSelect: _handleSelectCup,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RoastConfirmButton(
                label: '请喝这杯 · ${selected.price}',
                onPressed: busy ? null : () => _checkout.buy(selected),
              ),
              const SizedBox(height: 10),
              Text(
                '消耗型打赏，购买后不解锁任何学习功能或课程内容，仅表示支持开发者。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E5A48),
                  height: 1.4,
                ),
              ),
              if (_checkout.message != null) ...[
                const SizedBox(height: 8),
                Text(
                  _checkout.message!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _checkout.phase == TipPurchasePhase.failed
                        ? AppColors.wrong
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 吧台名场面分层交互区：底图店员 + 临时纠正气泡 + 三只双态茶杯 + 平移指杯手臂 + 动态倾斜贴纸。
class _CafeCounterStage extends StatelessWidget {
  const _CafeCounterStage({
    required this.products,
    required this.selectedIndex,
    required this.baristaBubbleText,
    required this.enabled,
    required this.onSelect,
  });

  final List<TipProduct> products;
  final int selectedIndex;
  final String? baristaBubbleText;
  final bool enabled;
  final ValueChanged<int> onSelect;

  static const _cupCentersX = [0.31, 0.465, 0.635];
  static const _cupHeightsFrac = [0.255, 0.34, 0.415];
  static const _cupAspects = [239 / 297, 266 / 364, 286 / 420];
  static const _cupBottomY = 0.905;

  static const _armAspect = 904 / 210;
  static const _fingertipNormX = 0.9973;
  static const _fingertipNormY = 0.3577;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    final moveDuration = animate
        ? const Duration(milliseconds: 260)
        : Duration.zero;
    final popDuration = animate
        ? const Duration(milliseconds: 200)
        : Duration.zero;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stageW = constraints.maxWidth;
        final stageH = stageW * 9 / 16;
        const stickerOverlap = 14.0;

        final selCupH = stageH * _cupHeightsFrac[selectedIndex];
        final selCenterX = stageW * _cupCentersX[selectedIndex];
        final selLidTop = stageH * _cupBottomY - selCupH;

        final armH = stageH * 0.27;
        final armW = armH * _armAspect;
        final targetTipX = selCenterX - stageW * 0.046;
        final targetTipY = selLidTop + stageH * 0.022;
        final armLeft = targetTipX - armW * _fingertipNormX;
        final armTop = targetTipY - armH * _fingertipNormY;

        final stickerW = math.min(stageW * 0.56, 214.0);
        const stickerH = 54.0;
        final double stickerLeft = (selCenterX - stickerW * 0.48)
            .clamp(10.0, math.max(10.0, stageW - stickerW - 10.0))
            .toDouble();
        final double arrowX = (selCenterX - stickerLeft)
            .clamp(32.0, stickerW - 28.0)
            .toDouble();

        return SizedBox(
          width: stageW,
          height: stageH + stickerOverlap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: stageH,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                    bottom: Radius.circular(8),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset(
                          'assets/images/tip/tip_stage_bg.jpg',
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                          excludeFromSemantics: true,
                        ),
                      ),
                      // 店员爻爻头顶左侧的三道呆住反应射线
                      Positioned(
                        left: stageW * 0.488,
                        top: stageH * 0.19,
                        width: stageW * 0.06,
                        height: stageH * 0.14,
                        child: const IgnorePointer(
                          child: CustomPaint(painter: _CoinnyRaysPainter()),
                        ),
                      ),
                      // 店员爻爻左上侧临时纠正气泡（1.7 秒自动淡出，切满次数后闭嘴）
                      Positioned(
                        left: 12,
                        right: stageW * 0.518,
                        top: stageH * 0.125,
                        child: IgnorePointer(
                          child: Align(
                            alignment: Alignment.topRight,
                            child: AnimatedSwitcher(
                              duration: popDuration,
                              switchInCurve: Curves.easeOutBack,
                              switchOutCurve: Curves.easeIn,
                              transitionBuilder: (child, animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: Tween<double>(
                                      begin: 0.9,
                                      end: 1.0,
                                    ).animate(animation),
                                    alignment: Alignment.bottomRight,
                                    child: child,
                                  ),
                                );
                              },
                              child: baristaBubbleText == null
                                  ? const SizedBox.shrink()
                                  : _BaristaSpeechBubble(
                                      key: ValueKey(baristaBubbleText),
                                      text: baristaBubbleText!,
                                    ),
                            ),
                          ),
                        ),
                      ),
                      // 吧台上的三只茶杯（矮 / 中 / 高）
                      for (var i = 0; i < products.length && i < 3; i++)
                        _buildCupLayer(
                          index: i,
                          product: products[i],
                          isSelected: i == selectedIndex,
                          stageW: stageW,
                          stageH: stageH,
                          popDuration: popDuration,
                        ),
                      // 前景水平平移指杯手臂（忽略点击以防遮挡下方左杯/中杯触控）
                      AnimatedPositioned(
                        duration: moveDuration,
                        curve: Curves.easeOutCubic,
                        left: armLeft,
                        top: armTop,
                        width: armW,
                        height: armH,
                        child: IgnorePointer(
                          child: Image.asset(
                            'assets/images/tip/tip_pointer_arm.png',
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 跨在吧台前缘上的顾客倾斜台词贴纸
              AnimatedPositioned(
                duration: moveDuration,
                curve: Curves.easeOutCubic,
                left: stickerLeft,
                bottom: 0,
                width: stickerW,
                height: stickerH,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -0.052,
                    child: CustomPaint(
                      painter: _SpeechStickerPainter(arrowX: arrowX),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: 12,
                          left: 12,
                          right: 12,
                        ),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: popDuration,
                            child: Text(
                              products[selectedIndex].offer.stickerLine,
                              key: ValueKey(
                                products[selectedIndex].offer.stickerLine,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: const Color(0xFF5A371B),
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCupLayer({
    required int index,
    required TipProduct product,
    required bool isSelected,
    required double stageW,
    required double stageH,
    required Duration popDuration,
  }) {
    final cupH = stageH * _cupHeightsFrac[index];
    final cupW = cupH * _cupAspects[index];
    final cx = stageW * _cupCentersX[index];
    final bottomY = stageH * _cupBottomY;
    final cupLeft = cx - cupW / 2;
    final cupTop = bottomY - cupH;

    const hitPadX = 10.0;
    const hitPadY = 12.0;

    return Positioned(
      left: cupLeft - hitPadX,
      top: cupTop - stageH * 0.11,
      width: cupW + hitPadX * 2,
      height: cupH + stageH * 0.11 + hitPadY,
      child: Semantics(
        button: true,
        selected: isSelected,
        enabled: enabled,
        label: product.offer.line,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('tip_cup_${product.offer.productId}'),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onSelect(index) : null,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (isSelected)
                Positioned(
                  left: -cupW * 0.18,
                  right: -cupW * 0.18,
                  top: stageH * 0.04,
                  bottom: 0,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0x68FFE680), Color(0x00FFE680)],
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: hitPadX + cupW * 0.12,
                width: cupW * 0.76,
                top: stageH * 0.015,
                height: stageH * 0.085,
                child: AnimatedScale(
                  scale: isSelected ? 1.0 : 0.0,
                  duration: popDuration,
                  curve: Curves.easeOutBack,
                  alignment: Alignment.bottomCenter,
                  child: const CustomPaint(painter: _CupPopRaysPainter()),
                ),
              ),
              Positioned(
                left: hitPadX,
                top: stageH * 0.11,
                width: cupW,
                height: cupH,
                child: AnimatedScale(
                  scale: isSelected ? 1.035 : 1.0,
                  duration: popDuration,
                  curve: Curves.easeOutBack,
                  alignment: Alignment.bottomCenter,
                  child: Image.asset(
                    isSelected
                        ? product.offer.selectedAssetPath
                        : product.offer.assetPath,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 店员爻爻左上角的轻巧对话气泡（右下带小尾巴指向店员）。
class _BaristaSpeechBubble extends StatelessWidget {
  const _BaristaSpeechBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final longLine = text.length > 6;
    return CustomPaint(
      painter: const _BaristaBubblePainter(),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          longLine ? 10 : 13,
          7,
          longLine ? 10 : 13,
          13,
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: const Color(0xFF5A371B),
            fontSize: longLine ? 12.0 : 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: longLine ? 0.0 : 0.2,
          ),
        ),
      ),
    );
  }
}

class _BaristaBubblePainter extends CustomPainter {
  const _BaristaBubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const tailH = 6.5;
    final bodyH = size.height - tailH;
    final bodyRect = Rect.fromLTWH(0, 0, size.width, bodyH);
    final rrect = RRect.fromRectAndRadius(bodyRect, const Radius.circular(12));

    final bodyPath = Path()..addRRect(rrect);
    final tailRight = math.max(20.0, size.width - 12.0);
    final tailPath = Path()
      ..moveTo(tailRight - 11, bodyH - 2)
      ..lineTo(tailRight + 2, size.height)
      ..lineTo(tailRight - 2, bodyH - 2)
      ..close();

    final combined = Path.combine(PathOperation.union, bodyPath, tailPath);

    final shadowPaint = Paint()
      ..color = const Color(0xFF6E4425)
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.translate(0, 2);
    canvas.drawPath(combined, shadowPaint);
    canvas.restore();

    final fillPaint = Paint()
      ..color = const Color(0xFFFFFDF7)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = const Color(0xFF6E4425)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(combined, fillPaint);
    canvas.drawPath(combined, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 呼应吧台木色与概念稿的深烤棕立体胶囊按钮。
class _RoastConfirmButton extends StatefulWidget {
  const _RoastConfirmButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_RoastConfirmButton> createState() => _RoastConfirmButtonState();
}

class _RoastConfirmButtonState extends State<_RoastConfirmButton> {
  static const _fill = Color(0xFF7B4B2A);
  static const _edge = Color(0xFF533118);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onPressed == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    const depth = 3.5;
    final sink = _pressed ? depth : 0.0;

    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onPressed,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.55,
          child: Padding(
            padding: const EdgeInsets.only(bottom: depth),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, sink, 0),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: ShapeDecoration(
                color: _fill,
                shape: const StadiumBorder(
                  side: BorderSide(color: _edge, width: 2),
                ),
                shadows: [
                  BoxShadow(color: _edge, offset: Offset(0, depth - sink)),
                ],
              ),
              child: Center(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: const Color(0xFFFFFDF7),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 选中茶杯盖顶部的三道放射小金光（`\ | /`）。
class _CupPopRaysPainter extends CustomPainter {
  const _CupPopRaysPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = const Color(0xFFFDD45B)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = const Color(0xFF4A311E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    void drawCapsule(Offset center, double angle, double length) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 5.5, height: length),
        const Radius.circular(99),
      );
      canvas.drawRRect(rrect, fill);
      canvas.drawRRect(rrect, stroke);
      canvas.restore();
    }

    final h = size.height;
    drawCapsule(Offset(size.width * 0.22, h * 0.62), -0.45, h * 0.56);
    drawCapsule(Offset(size.width * 0.50, h * 0.46), 0.0, h * 0.64);
    drawCapsule(Offset(size.width * 0.78, h * 0.62), 0.45, h * 0.56);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 店员爻爻左上侧的三道反应小射线。
class _CoinnyRaysPainter extends CustomPainter {
  const _CoinnyRaysPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = const Color(0xFFFDD45B)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = const Color(0xFF5A3B1E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    void drawTick(Offset center, double angle, double width) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: width, height: 4.8),
        const Radius.circular(99),
      );
      canvas.drawRRect(rrect, fill);
      canvas.drawRRect(rrect, stroke);
      canvas.restore();
    }

    drawTick(
      Offset(size.width * 0.62, size.height * 0.18),
      0.42,
      size.width * 0.62,
    );
    drawTick(
      Offset(size.width * 0.46, size.height * 0.50),
      0.18,
      size.width * 0.58,
    );
    drawTick(
      Offset(size.width * 0.52, size.height * 0.80),
      -0.12,
      size.width * 0.54,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 带向上指示小箭头的奶油贴纸气泡。
class _SpeechStickerPainter extends CustomPainter {
  const _SpeechStickerPainter({required this.arrowX});

  final double arrowX;

  @override
  void paint(Canvas canvas, Size size) {
    const arrowH = 12.0;
    const arrowHalfW = 7.5;
    final bodyRect = Rect.fromLTWH(0, arrowH, size.width, size.height - arrowH);
    final radius = (size.height - arrowH) * 0.44;
    final rrect = RRect.fromRectAndRadius(bodyRect, Radius.circular(radius));

    final bodyPath = Path()..addRRect(rrect);
    final double clampedX = arrowX
        .clamp(radius + arrowHalfW, size.width - radius - arrowHalfW)
        .toDouble();
    final arrowPath = Path()
      ..moveTo(clampedX - arrowHalfW, arrowH + 2)
      ..lineTo(clampedX + 2, 0)
      ..lineTo(clampedX + arrowHalfW, arrowH + 2)
      ..close();

    final combined = Path.combine(PathOperation.union, bodyPath, arrowPath);

    final shadowPaint = Paint()
      ..color = const Color(0xFF6E4425)
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.translate(0, 2.5);
    canvas.drawPath(combined, shadowPaint);
    canvas.restore();

    final fillPaint = Paint()
      ..color = const Color(0xFFFFFDF7)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = const Color(0xFF6E4425)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(combined, fillPaint);
    canvas.drawPath(combined, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpeechStickerPainter oldDelegate) =>
      oldDelegate.arrowX != arrowX;
}
