import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 浅绿底加圆点纹理的页面背景。
class AppBackground extends StatelessWidget {
  final Widget child;
  final bool constrainContent;

  const AppBackground({
    super.key,
    required this.child,
    this.constrainContent = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DotPainter(),
      child: constrainContent ? AppContent(child: child) : child,
    );
  }
}

/// 按窗口可用宽度布局，兼容 iPad 横竖屏和分屏。
/// 背景铺满窗口，阅读、答题和地图内容保持合适的行宽。
class AppContent extends StatelessWidget {
  static const maxWidth = 760.0;

  final Widget child;

  const AppContent({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final fold = verticalDivision(context);
    // 竖折痕把窗口分成左右两半。内容留在左半边，避免正文和按钮压在折痕上。
    if (fold != null) {
      return Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: fold.left, child: child),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

/// 短边不小于 600 视为宽窗口。Duo 内屏满足这个条件，外屏仍走手机布局。
bool isTabletWindow(BuildContext context) =>
    MediaQuery.sizeOf(context).shortestSide >= 600;

/// 当前生效的折痕。没有折痕，或系统还没给出区域时返回 null。
Rect? activeDivision(BuildContext context) {
  for (final feature in MediaQuery.displayFeaturesOf(context)) {
    if (feature.bounds.isEmpty) continue;
    if (feature.type != DisplayFeatureType.fold &&
        feature.type != DisplayFeatureType.hinge) {
      continue;
    }
    return feature.bounds;
  }
  return null;
}

/// 竖折痕：左右分栏。
Rect? verticalDivision(BuildContext context) {
  final fold = activeDivision(context);
  if (fold == null || fold.height < fold.width) return null;
  return fold;
}

/// 横折痕：上下分栏。
Rect? horizontalDivision(BuildContext context) {
  final fold = activeDivision(context);
  if (fold == null || fold.width <= fold.height) return null;
  return fold;
}

/// 平板窗口高时把题卡往下放一些，避免内容全挤在屏幕上半部分。
/// 按窗口高度而不是内容高度算，答题后反馈展开时题目不会跳动。
/// 横折痕出现时不再下移，改由 [FoldClearance] 把题卡放到折痕下面。
double tabletTopInset(BuildContext context) {
  if (!isTabletWindow(context) || horizontalDivision(context) != null) return 0;
  return math.max(0, (MediaQuery.sizeOf(context).height - 750) * 0.45);
}

/// 方形图示在宽栏里会跟着变得很高。窗口偏矮时按高度收窄，
/// 给口诀和底部按钮留出位置。
class FigureBounds extends StatelessWidget {
  final Widget child;

  const FigureBounds({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final short = size.height < 760;
    if (!isTabletWindow(context) && !short) return child;
    // 课前页还有标题栏。窗口偏矮时图示再收一些，口诀才不会被开始按钮挡住。
    final fold = horizontalDivision(context);
    final cap = fold != null
        ? math.min(220.0, math.max(108.0, fold.top * 0.42))
        : size.height < 760
        ? math.max(108.0, size.height * 0.18)
        : math.max(360.0, size.height * 0.47);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: cap),
        child: child,
      ),
    );
  }
}

/// 这个 Flutter 版本的对话框不会自己躲开折痕。有折痕时把弹窗放到左上半屏。
Widget foldSafeDialog(Widget dialog) {
  return DisplayFeatureSubScreen(child: dialog);
}

/// 横折痕穿过这块内容时，把它整体移到折痕下方。
class FoldClearance extends StatefulWidget {
  final Widget child;

  const FoldClearance({super.key, required this.child});

  @override
  State<FoldClearance> createState() => _FoldClearanceState();
}

class _FoldClearanceState extends State<FoldClearance> {
  final _key = GlobalKey();
  double _top = 0;

  @override
  Widget build(BuildContext context) {
    final fold = horizontalDivision(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure(fold));
    return Padding(
      padding: EdgeInsets.only(top: fold == null ? 0 : _top),
      child: KeyedSubtree(key: _key, child: widget.child),
    );
  }

  void _measure(Rect? fold) {
    if (!mounted) return;
    if (fold == null) {
      if (_top != 0) setState(() => _top = 0);
      return;
    }
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy - _top;
    final bottom = top + box.size.height;
    final crosses = bottom > fold.top && top < fold.bottom;
    final next = crosses ? math.max(0.0, fold.bottom - top) : 0.0;
    if ((next - _top).abs() > 0.5) setState(() => _top = next);
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.page);
    final dot = Paint()..color = AppColors.pageDot;
    const step = 20.0;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) => false;
}

/// 描边加实色下投影的卡片。传了 [onTap] 时按下会下沉。
class TactileCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final Color? shadowColor;
  final double borderWidth;
  final double radius;
  final double depth;
  final VoidCallback? onTap;

  /// 子组件超出圆角时裁掉，用于带装饰底纹的卡片。
  final bool clip;

  const TactileCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.card,
    this.borderColor = AppColors.border,
    this.shadowColor,
    this.borderWidth = 2,
    this.radius = 24,
    this.depth = 4,
    this.onTap,
    this.clip = false,
  });

  @override
  State<TactileCard> createState() => _TactileCardState();
}

class _TactileCardState extends State<TactileCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() {
      _pressed = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final shadow =
        widget.shadowColor ?? AppColors.border.withValues(alpha: 0.18);
    final sink = _pressed ? widget.depth / 2 : 0.0;
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, sink, 0),
      padding: widget.padding,
      clipBehavior: widget.clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: widget.borderColor,
          width: widget.borderWidth,
        ),
        boxShadow: [
          BoxShadow(color: shadow, offset: Offset(0, widget.depth - sink)),
          BoxShadow(
            color: AppColors.border.withValues(alpha: 0.06),
            offset: const Offset(0, 8),
            blurRadius: 16,
          ),
        ],
      ),
      child: widget.child,
    );
    final padded = Padding(
      padding: EdgeInsets.only(bottom: widget.depth),
      child: card,
    );
    if (widget.onTap == null) return padded;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: padded,
    );
  }
}

enum TactileButtonStyle { primary, secondary, danger }

/// 胶囊按钮。按下时下沉，投影收起。[onPressed] 为空时变淡且不可点。
class TactileButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final TactileButtonStyle style;
  final bool large;

  const TactileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style = TactileButtonStyle.primary,
    this.large = false,
  });

  @override
  State<TactileButton> createState() => _TactileButtonState();
}

class _TactileButtonState extends State<TactileButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onPressed == null || _pressed == value) return;
    setState(() {
      _pressed = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (
      Color fill,
      Color border,
      Color shadow,
      Color foreground,
    ) = switch (widget.style) {
      TactileButtonStyle.primary => (
        AppColors.cheese,
        AppColors.shadow,
        AppColors.shadow,
        scheme.primary,
      ),
      TactileButtonStyle.secondary => (
        scheme.surface,
        AppColors.border,
        AppColors.border,
        scheme.primary,
      ),
      TactileButtonStyle.danger => (
        AppColors.wrongBg,
        AppColors.wrong,
        AppColors.wrongShadow,
        AppColors.wrong,
      ),
    };
    final depth = widget.large ? 4.0 : 3.0;
    final sink = _pressed ? depth : 0.0;
    final textStyle =
        (widget.large
                ? Theme.of(context).textTheme.headlineSmall
                : Theme.of(context).textTheme.labelLarge)
            ?.copyWith(color: foreground, letterSpacing: widget.large ? 1 : 0);
    final iconSize = widget.large ? 24.0 : 18.0;
    final enabled = widget.onPressed != null;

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
          opacity: enabled ? 1 : 0.5,
          child: Padding(
            padding: EdgeInsets.only(bottom: depth),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOut,
              width: widget.large ? double.infinity : null,
              transform: Matrix4.translationValues(0, sink, 0),
              padding: EdgeInsets.symmetric(
                horizontal: widget.large ? 24 : 14,
                vertical: widget.large ? 16 : 10,
              ),
              decoration: ShapeDecoration(
                color: fill,
                shape: StadiumBorder(side: BorderSide(color: border, width: 2)),
                shadows: [
                  BoxShadow(color: shadow, offset: Offset(0, depth - sink)),
                  if (widget.large && !_pressed)
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: 0.18),
                      offset: const Offset(0, 8),
                      blurRadius: 16,
                    ),
                ],
              ),
              child: Row(
                mainAxisSize: widget.large
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: iconSize, color: foreground),
                    SizedBox(width: widget.large ? 8 : 6),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      style: textStyle,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (widget.trailingIcon != null) ...[
                    SizedBox(width: widget.large ? 8 : 6),
                    Icon(
                      widget.trailingIcon,
                      size: iconSize,
                      color: foreground,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 小胶囊标签。
class Pill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final Color? border;
  final Color? iconColor;

  const Pill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
    this.border,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: ShapeDecoration(
        color: background,
        shape: StadiumBorder(
          side: border == null
              ? BorderSide.none
              : BorderSide(color: border!, width: 1.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: iconColor ?? foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

/// 卡片内标题：左侧一个色点，右侧可放附加信息。
class SectionTitle extends StatelessWidget {
  final String title;
  final Color? dotColor;
  final IconData? icon;
  final Widget? trailing;

  const SectionTitle({
    super.key,
    required this.title,
    this.dotColor,
    this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        if (icon != null)
          Icon(icon, size: 20, color: scheme.primary)
        else
          Container(
            width: 10,
            height: 16,
            decoration: BoxDecoration(
              color: dotColor ?? scheme.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: scheme.primary),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// 描边圆形图标按钮，用在详情页顶栏。
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final button = TactileCard(
      onTap: onPressed,
      padding: const EdgeInsets.all(8),
      radius: 20,
      depth: 3,
      color: scheme.surfaceContainerLowest,
      shadowColor: AppColors.border,
      child: Icon(icon, size: 20, color: scheme.primary),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// 二级页面顶栏：返回键、居中的标题胶囊、右侧操作。
class DetailHeader extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? trailing;

  const DetailHeader({
    super.key,
    required this.title,
    this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.arrow_back,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Center(
              child: TactileCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                radius: 999,
                depth: 3,
                color: scheme.surfaceContainerLowest,
                shadowColor: AppColors.border,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon ?? Icons.menu_book,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          trailing ?? const SizedBox(width: 40),
        ],
      ),
    );
  }
}

/// 一级页面的大标题行。
class PageHeader extends StatelessWidget {
  final String title;
  final Widget? badge;
  final Widget? trailing;

  const PageHeader({super.key, required this.title, this.badge, this.trailing});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineLarge?.copyWith(color: scheme.primary),
          ),
          if (badge != null) ...[const SizedBox(width: 8), badge!],
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class AppNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const AppNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// 底部导航：圆角顶边，选中项用薄荷绿胶囊包住。
class AppBottomNav extends StatelessWidget {
  final List<AppNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          top: BorderSide(
            color: AppColors.border.withValues(alpha: 0.2),
            width: 2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.border.withValues(alpha: 0.1),
            offset: const Offset(0, -4),
            blurRadius: 16,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < items.length; i++)
                _NavButton(
                  item: items[i],
                  active: i == currentIndex,
                  onTap: () => onTap(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final AppNavItem item;
  final bool active;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? scheme.onSecondaryFixed : scheme.onSurfaceVariant;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(
          horizontal: active ? 20 : 12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: active ? scheme.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: active
              ? const [BoxShadow(color: AppColors.shadow, offset: Offset(0, 2))]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? item.activeIcon : item.icon,
              size: 22,
              color: active ? scheme.secondary : color,
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 全站统一的手绘触感立体进度条：
/// 2px 棕褐描边 + 实色底影 + 凹槽轨道 + 3D 高光胶囊填充 + 可选答对扫光。
class TactileProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final Color? rimColor;
  final double height;
  final bool animate;
  final int pulseTick;

  const TactileProgressBar({
    super.key,
    required this.value,
    this.color = AppColors.stageSymbols,
    this.rimColor,
    this.height = 16,
    this.animate = true,
    this.pulseTick = 0,
  });

  static Color _resolveRimColor(Color fill) {
    if (fill == AppColors.stageSymbols) return AppColors.stageSymbolsEdge;
    if (fill == AppColors.stageCasting) return AppColors.stageCastingEdge;
    if (fill == AppColors.stageReading) return AppColors.stageReadingEdge;
    if (fill == AppColors.cheese) return AppColors.stageCastingEdge;
    if (fill == AppColors.mapGold) return AppColors.mapOrange;
    final hsl = HSLColor.fromColor(fill);
    return hsl.withLightness((hsl.lightness - 0.16).clamp(0.0, 1.0)).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final effectiveRim = rimColor ?? _resolveRimColor(color);
    final shadowDepth = (height * 0.14).clamp(1.5, 2.5);

    return Padding(
      padding: EdgeInsets.only(bottom: shadowDepth),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.unseenBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.border, width: 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.border.withValues(alpha: 0.24),
              offset: Offset(0, shadowDepth),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 轨道顶部微凹槽阴影，做出压进纸面的槽感。
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: (height * 0.17).clamp(2.0, 3.0),
                child: ColoredBox(
                  color: AppColors.unseenBar.withValues(alpha: 0.45),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth;
                  final innerHeight = constraints.maxHeight;
                  final targetWidth = clamped <= 0
                      ? 0.0
                      : math.min(
                          maxWidth,
                          math.max(innerHeight, maxWidth * clamped),
                        );

                  return Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: animate
                          ? const Duration(milliseconds: 360)
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      width: targetWidth,
                      height: innerHeight,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: LayoutBuilder(
                        builder: (context, fillConstraints) {
                          final w = fillConstraints.maxWidth;
                          if (w < 6) return const SizedBox.shrink();
                          final rimHeight = (innerHeight * 0.25).clamp(
                            2.0,
                            3.5,
                          );
                          final highlightTop = (innerHeight * 0.18).clamp(
                            1.5,
                            2.5,
                          );
                          final highlightHeight = (innerHeight * 0.25).clamp(
                            2.0,
                            3.5,
                          );
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              // 底部 3D 暗边，呼应全站立体触感。
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                height: rimHeight,
                                child: AnimatedContainer(
                                  duration: animate
                                      ? const Duration(milliseconds: 260)
                                      : Duration.zero,
                                  color: effectiveRim.withValues(alpha: 0.42),
                                ),
                              ),
                              // 顶部手绘胶囊高光条。
                              if (w >= 14)
                                Positioned(
                                  top: highlightTop,
                                  left: 5,
                                  right: 5,
                                  height: highlightHeight,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.52,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              // 答对时一道利落的斜向高光扫过进度条。
                              if (animate && pulseTick > 0)
                                TweenAnimationBuilder<double>(
                                  key: ValueKey(pulseTick),
                                  tween: Tween(begin: 0.0, end: 1.0),
                                  duration: const Duration(milliseconds: 380),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, t, _) {
                                    if (t >= 1.0) {
                                      return const SizedBox.shrink();
                                    }
                                    return CustomPaint(
                                      painter: _BarShinePainter(progress: t),
                                    );
                                  },
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarShinePainter extends CustomPainter {
  final double progress;

  const _BarShinePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final bandWidth = (size.height * 1.4).clamp(18.0, 32.0);
    final startX = -bandWidth + (size.width + bandWidth * 2) * progress;
    final fade = math.sin(progress * math.pi).clamp(0.0, 1.0);
    final skew = size.height * 0.45;
    final path = Path()
      ..moveTo(startX + skew, 0)
      ..lineTo(startX + bandWidth + skew, 0)
      ..lineTo(startX + bandWidth, size.height)
      ..lineTo(startX, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = Colors.white.withValues(alpha: 0.45 * fade),
    );
  }

  @override
  bool shouldRepaint(covariant _BarShinePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 多段进度条，各段比例之和不超过 1，剩下的露出底色。
class TactileSegmentBar extends StatelessWidget {
  final List<(double, Color)> segments;
  final double height;

  const TactileSegmentBar({
    super.key,
    required this.segments,
    this.height = 14,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.35)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Row(
              children: [
                for (final (ratio, color) in segments)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    width: constraints.maxWidth * ratio.clamp(0.0, 1.0),
                    color: color,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 卡片入场：自下轻轻弹入。关闭动画时直接显示。
class SpringEntry extends StatelessWidget {
  final Widget child;
  final Duration delay;

  const SpringEntry({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final total = delay + const Duration(milliseconds: 560);
    final start = total.inMilliseconds == 0
        ? 0.0
        : delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: const Cubic(0.16, 1, 0.3, 1)),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 18),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

OverlayEntry? _toastEntry;

/// 顶部胶囊提示，两秒后消失。连续调用会替换上一条。
void showAppToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  final previous = _toastEntry;
  _toastEntry = null;
  previous?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) {
      return Positioned(
        top: MediaQuery.paddingOf(context).top + 12,
        left: 24,
        right: 24,
        child: _AppToast(
          message: message,
          onFinished: () {
            if (_toastEntry != entry) return;
            _toastEntry = null;
            entry.remove();
          },
        ),
      );
    },
  );
  _toastEntry = entry;
  overlay.insert(entry);
}

class _AppToast extends StatefulWidget {
  final String message;
  final VoidCallback onFinished;

  const _AppToast({required this.message, required this.onFinished});

  @override
  State<_AppToast> createState() => _AppToastState();
}

class _AppToastState extends State<_AppToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _life;

  @override
  void initState() {
    super.initState();
    _life =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 1800),
          )
          ..forward().whenComplete(() {
            if (mounted) widget.onFinished();
          });
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: Center(
        child: SpringEntry(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.surfaceContainerLowest,
                  shape: const StadiumBorder(
                    side: BorderSide(color: AppColors.border, width: 2),
                  ),
                  shadows: [
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: 0.18),
                      offset: const Offset(0, 4),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 17,
                        color: AppColors.correct,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: scheme.primary),
                        ),
                      ),
                    ],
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
