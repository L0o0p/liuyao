import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/question.dart';
import '../services/sfx_service.dart';
import '../theme/app_theme.dart';
import 'ba_gua_icon.dart';
import 'choice_label.dart';
import 'coinny.dart';
import 'gua_diagram.dart';
import 'tactile.dart';
import 'yao_gua_icon.dart';

Widget? _optionLeading(String option, {double? size}) {
  return YaoGuaFishIcon.forOption(option, size: size ?? 24) ??
      BaGuaIcon.forOption(option, size: size ?? 28);
}

class FlipCard extends StatefulWidget {
  final Question question;
  final int combo;
  final void Function(Duration elapsed)? onCorrectAnswer;
  final void Function(String userAnswer, Duration elapsed)? onWrongAnswer;

  /// 答错后点击「下一题」，由外部页面负责翻页
  final VoidCallback? onNext;

  /// 答错时附在正确答案下面的说明。
  final String? wrongHint;

  /// 答错讲解里的「查表」。外部压栈打开，返回时本卡状态不变。
  final VoidCallback? onLookup;

  const FlipCard({
    super.key,
    required this.question,
    this.combo = 0,
    this.onCorrectAnswer,
    this.onWrongAnswer,
    this.onNext,
    this.wrongHint,
    this.onLookup,
  });

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard> with TickerProviderStateMixin {
  String? selectedOption;
  bool hasAnswered = false;
  bool isCorrect = false;
  bool hasRequestedNext = false;
  late final DateTime _shownAt;

  late final AnimationController _popController;
  late final AnimationController _sparkleController;
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shownAt = DateTime.now();
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _sparkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
  }

  @override
  void dispose() {
    _popController.dispose();
    _sparkleController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  bool _shouldAnimate(BuildContext context) => Coinny.shouldAnimate(context);

  void _choose(String option) {
    final elapsed = DateTime.now().difference(_shownAt);
    final correct = option == widget.question.correctAnswer;
    final animate = _shouldAnimate(context);

    setState(() {
      selectedOption = option;
      hasAnswered = true;
      isCorrect = correct;
    });

    if (correct) {
      final nextCombo = widget.combo + 1;
      SfxService.instance.playCorrect(combo: nextCombo);
      if (nextCombo >= 3) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.lightImpact();
      }
      if (animate) {
        _popController.forward(from: 0);
        _sparkleController.forward(from: 0);
      }
    } else {
      SfxService.instance.playWrong();
      HapticFeedback.heavyImpact();
      if (animate) {
        _shakeController.forward(from: 0);
      }
    }

    // 答对短暂停顿，让对错反馈留在屏幕上，再进入下一题。
    if (correct && widget.onCorrectAnswer != null) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (!mounted) return;
        widget.onCorrectAnswer!(elapsed);
      });
    } else if (!correct && widget.onWrongAnswer != null) {
      widget.onWrongAnswer!(option, elapsed);
    }
  }

  Widget _wrapSelectedOption({
    required String option,
    required bool animate,
    required Widget child,
  }) {
    if (!animate || !hasAnswered || option != selectedOption) {
      return child;
    }
    if (isCorrect) {
      return AnimatedBuilder(
        animation: Listenable.merge([_popController, _sparkleController]),
        builder: (context, inner) {
          final popT = _popController.value;
          final scale = 1.0 + 0.035 * math.sin(popT * math.pi);
          final sparkleT = _sparkleController.value;
          final showSparkles = sparkleT > 0.0 && sparkleT < 1.0;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Transform.scale(scale: scale, child: inner),
              if (showSparkles)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _OptionSparklePainter(progress: sparkleT),
                    ),
                  ),
                ),
            ],
          );
        },
        child: child,
      );
    }
    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, inner) {
        final t = _shakeController.value;
        final dx = math.sin(t * math.pi * 3) * (1 - t) * 7.0;
        return Transform.translate(offset: Offset(dx, 0), child: inner);
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final size = MediaQuery.of(context).size;
    final isSmallScreen = size.height < 700 || size.width < 400;
    final questionFontSize = isSmallScreen ? 20.0 : 24.0;
    final verticalSpacing = isSmallScreen ? 16.0 : 24.0;
    final animate = _shouldAnimate(context);

    final padding = isSmallScreen ? 12.0 : 16.0;
    final guaVisual = QuestionGuaVisual.forQuestion(widget.question);

    final content = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        padding,
        padding + tabletTopInset(context),
        padding,
        padding,
      ),
      child: TactileCard(
        padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
        shadowColor: AppColors.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.25),
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (guaVisual != null) ...[
                    guaVisual,
                    const SizedBox(height: 12),
                  ],
                  Text(
                    widget.question.text,
                    style: TextStyle(
                      fontSize: questionFontSize,
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            SizedBox(height: verticalSpacing),
            for (final option in widget.question.options)
              Padding(
                padding: EdgeInsets.symmetric(vertical: isSmallScreen ? 5 : 6),
                child: _wrapSelectedOption(
                  option: option,
                  animate: animate,
                  child: _OptionButton(
                    label: choiceLabel(option),
                    leading: _optionLeading(option),
                    compact: isSmallScreen,
                    state: !hasAnswered
                        ? _OptionState.idle
                        : option == widget.question.correctAnswer
                        ? _OptionState.correct
                        : option == selectedOption
                        ? _OptionState.wrong
                        : _OptionState.faded,
                    onPressed: hasAnswered ? null : () => _choose(option),
                  ),
                ),
              ),
            if (hasAnswered) ...[
              SizedBox(height: isSmallScreen ? 12 : 16),
              _Feedback(
                correct: isCorrect,
                answer: choiceLabel(widget.question.correctAnswer),
                answerIcon: _optionLeading(
                  widget.question.correctAnswer,
                  size: 22,
                ),
                hint: isCorrect ? null : widget.wrongHint,
                compact: isSmallScreen,
              ),
              if (!isCorrect && widget.onLookup != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    SfxService.instance.playTap();
                    widget.onLookup!();
                  },
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('查表'),
                ),
              ],
              // 答错时由用户确认看清答案后再进入下一题
              if (!isCorrect && widget.onNext != null) ...[
                const SizedBox(height: 12),
                TactileButton(
                  label: '下一题',
                  trailingIcon: Icons.arrow_forward,
                  onPressed: hasRequestedNext
                      ? null
                      : () {
                          SfxService.instance.playTap();
                          setState(() {
                            hasRequestedNext = true;
                          });
                          widget.onNext!();
                        },
                ),
              ],
            ],
            if (!hasAnswered)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '选出正确答案',
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(color: scheme.outline),
                ),
              ),
          ],
        ),
      ),
    );

    if (!animate) return content;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(14.0 * (1.0 - value), 0),
            child: child,
          ),
        );
      },
      child: content,
    );
  }
}

class _OptionSparklePainter extends CustomPainter {
  final double progress;

  const _OptionSparklePainter({required this.progress});

  static const List<
    ({double ax, double ay, double dx, double dy, Color color, double size})
  >
  _sparks = [
    (ax: 0.03, ay: 0.15, dx: -14, dy: -12, color: AppColors.cheese, size: 5.5),
    (
      ax: 0.14,
      ay: 0.0,
      dx: -6,
      dy: -16,
      color: AppColors.stageSymbols,
      size: 4.5,
    ),
    (ax: 0.86, ay: 0.0, dx: 7, dy: -15, color: AppColors.mapGold, size: 5.0),
    (
      ax: 0.97,
      ay: 0.18,
      dx: 15,
      dy: -11,
      color: AppColors.stageSymbols,
      size: 5.5,
    ),
    (
      ax: 0.04,
      ay: 0.85,
      dx: -13,
      dy: 11,
      color: AppColors.masteredBar,
      size: 4.5,
    ),
    (ax: 0.22, ay: 1.0, dx: -5, dy: 14, color: AppColors.cheese, size: 4.0),
    (ax: 0.78, ay: 1.0, dx: 6, dy: 14, color: AppColors.masteredBar, size: 4.0),
    (ax: 0.96, ay: 0.82, dx: 14, dy: 12, color: AppColors.cheese, size: 5.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final ease = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final fade = (1.0 - progress).clamp(0.0, 1.0);
    final scale = (0.45 + 0.75 * math.sin(progress * math.pi)).clamp(0.0, 1.2);

    for (final s in _sparks) {
      final cx = size.width * s.ax + s.dx * ease;
      final cy = size.height * s.ay + s.dy * ease;
      final r = s.size * scale;
      if (r <= 0.2) continue;

      final paint = Paint()
        ..color = s.color.withValues(alpha: fade)
        ..style = PaintingStyle.fill;
      _drawFourPointStar(canvas, Offset(cx, cy), r, paint);
    }
  }

  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    final inner = radius * 0.38;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - radius, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _OptionSparklePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

enum _OptionState { idle, correct, wrong, faded }

class _OptionButton extends StatelessWidget {
  final String label;
  final Widget? leading;
  final _OptionState state;
  final bool compact;
  final VoidCallback? onPressed;

  const _OptionButton({
    required this.label,
    this.leading,
    required this.state,
    required this.compact,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (
      Color fill,
      Color border,
      Color shadow,
      Color text,
    ) = switch (state) {
      _OptionState.idle => (
        scheme.surfaceContainerLowest,
        AppColors.border,
        AppColors.border,
        scheme.primary,
      ),
      _OptionState.correct => (
        AppColors.masteredBg,
        AppColors.masteredBorder,
        AppColors.masteredShadow,
        AppColors.masteredText,
      ),
      _OptionState.wrong => (
        AppColors.wrongBg,
        AppColors.wrong,
        AppColors.wrongShadow,
        AppColors.wrong,
      ),
      _OptionState.faded => (
        scheme.surfaceContainer,
        scheme.outlineVariant,
        scheme.outlineVariant,
        scheme.outline,
      ),
    };
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: shadow, offset: const Offset(0, 3))],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: fill,
          foregroundColor: text,
          disabledBackgroundColor: fill,
          disabledForegroundColor: text,
          padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: border, width: 2),
          ),
          textStyle: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontSize: compact ? 16 : 18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (state == _OptionState.correct) ...[
              const Icon(Icons.check_circle, size: 20),
              const SizedBox(width: 6),
            ],
            if (state == _OptionState.wrong) ...[
              const Icon(Icons.cancel, size: 20),
              const SizedBox(width: 6),
            ],
            if (leading case final leading?) ...[
              Opacity(
                opacity: state == _OptionState.faded ? 0.45 : 1,
                child: leading,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  final bool correct;
  final String answer;
  final Widget? answerIcon;
  final String? hint;
  final bool compact;

  const _Feedback({
    required this.correct,
    required this.answer,
    this.answerIcon,
    required this.hint,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = correct ? AppColors.correct : AppColors.wrong;
    final hint = this.hint;
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: correct ? AppColors.correctBg : AppColors.wrongBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent, width: 2),
        boxShadow: [
          BoxShadow(
            color: correct ? AppColors.masteredShadow : AppColors.wrongShadow,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                correct ? Icons.check_circle : Icons.cancel,
                color: accent,
                size: compact ? 26 : 30,
              ),
              const SizedBox(width: 8),
              Text(
                correct ? '正确！' : '错误',
                style: textTheme.headlineMedium?.copyWith(color: accent),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: '正确答案：'),
                if (answerIcon case final icon?) ...[
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: icon,
                  ),
                  const TextSpan(text: ' '),
                ],
                TextSpan(text: answer),
              ],
            ),
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (hint != null && hint.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}
