import 'package:flutter/material.dart';

import '../data/ba_gua.dart';
import '../data/knowledge_catalog.dart';
import '../data/shi_ying.dart';
import '../models/question.dart';
import '../theme/app_theme.dart';

/// 单根爻画：阳爻一整条，阴爻中间断开。
class YaoLineBar extends StatelessWidget {
  final bool isYang;
  final double width;
  final double height;
  final Color? color;

  const YaoLineBar({
    super.key,
    required this.isYang,
    this.width = 72,
    this.height = 8,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final fill = color ?? Theme.of(context).colorScheme.primary;
    final radius = BorderRadius.circular(height / 2);
    if (isYang) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: fill, borderRadius: radius),
      );
    }
    final gap = (width * 0.16).clamp(6.0, 14.0);
    final part = (width - gap) / 2;
    return SizedBox(
      width: width,
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: part,
            height: height,
            decoration: BoxDecoration(color: fill, borderRadius: radius),
          ),
          Container(
            width: part,
            height: height,
            decoration: BoxDecoration(color: fill, borderRadius: radius),
          ),
        ],
      ),
    );
  }
}

/// 三爻经卦图（自上而下画：天、人、地）。
class TrigramLinesView extends StatelessWidget {
  /// 自下而上三爻：`[地, 人, 天]`。
  final List<bool> lines;
  final double width;
  final double height;
  final double gap;

  /// 若指定 0..2，则高亮这一爻（自下而上计数）。
  final int? highlightLocalIndex;

  const TrigramLinesView({
    super.key,
    required this.lines,
    this.width = 68,
    this.height = 7,
    this.gap = 6,
    this.highlightLocalIndex,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 2; i >= 0; i--) ...[
          if (i < 2) SizedBox(height: gap),
          YaoLineBar(
            isYang: lines[i],
            width: width,
            height: height,
            color: highlightLocalIndex == i
                ? AppColors.stageReadingEdge
                : scheme.primary,
          ),
        ],
      ],
    );
  }
}

/// 题干附带的卦象图：
/// - 八经卦题：展示三爻符号
/// - 纳甲题：展示内外三爻，并标出要装地支的那一爻
/// - 寻世应 / 寻找卦宫 / 寻六亲题：展示完整六爻（分上卦、下卦），方便直接套口诀推算
class QuestionGuaVisual extends StatelessWidget {
  final Widget child;

  const QuestionGuaVisual._({required this.child});

  static QuestionGuaVisual? forQuestion(Question question) {
    final trigramName = question.context['trigram'];
    final rawYaoIndex = question.context['yaoIndex'];
    final guaName = question.context['gua'];

    if (question.questionType == KnowledgeCatalog.baGuaType &&
        trigramName != null) {
      final info = baGuaByName(trigramName);
      if (info == null) return null;
      return QuestionGuaVisual._(
        child: _TrigramPromptBadge(info: info),
      );
    }

    if (question.questionType == KnowledgeCatalog.naJiaType &&
        trigramName != null &&
        rawYaoIndex != null) {
      final info = baGuaByName(trigramName);
      final yaoIndex = int.tryParse(rawYaoIndex);
      if (info == null || yaoIndex == null || yaoIndex < 0 || yaoIndex >= 6) {
        return null;
      }
      return QuestionGuaVisual._(
        child: _NaJiaPromptBadge(info: info, yaoIndex: yaoIndex),
      );
    }

    if ((question.questionType == KnowledgeCatalog.shiYingType ||
            question.questionType == KnowledgeCatalog.guaGongType ||
            question.questionType == KnowledgeCatalog.liuQinType) &&
        guaName != null) {
      final pair = splitHexagram(guaName);
      if (pair == null) return null;
      return QuestionGuaVisual._(
        child: _HexagramPromptBadge(upper: pair.upper, lower: pair.lower),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) => child;
}

class _TrigramPromptBadge extends StatelessWidget {
  final BaGuaInfo info;

  const _TrigramPromptBadge({required this.info});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.border.withValues(alpha: 0.35),
            width: 2,
          ),
        ),
        child: TrigramLinesView(
          lines: info.lines,
          width: 108,
          height: 11,
          gap: 9,
        ),
      ),
    );
  }
}

class _NaJiaPromptBadge extends StatelessWidget {
  final BaGuaInfo info;
  final int yaoIndex;

  const _NaJiaPromptBadge({required this.info, required this.yaoIndex});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isInner = yaoIndex < 3;
    final localTarget = yaoIndex % 3;
    final startIdx = isInner ? 0 : 3;

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.border.withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${isInner ? '下卦（内卦）' : '上卦（外卦）'} · ${info.fullLabel}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (var local = 2; local >= 0; local--) ...[
              if (local < 2) const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      yaoPositionNames[startIdx + local],
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: local == localTarget
                            ? AppColors.stageReadingEdge
                            : scheme.outline,
                        fontWeight: local == localTarget
                            ? FontWeight.w900
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  YaoLineBar(
                    isYang: info.lines[local],
                    width: 84,
                    height: 9,
                    color: local == localTarget
                        ? AppColors.stageReadingEdge
                        : scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 24,
                    child: Text(
                      local == localTarget ? '？' : '',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.stageReadingEdge,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HexagramPromptBadge extends StatelessWidget {
  final BaGuaInfo upper;
  final BaGuaInfo lower;

  const _HexagramPromptBadge({required this.upper, required this.lower});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.border.withValues(alpha: 0.28),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HalfGuaRow(
              tag: '上${upper.name}',
              lines: upper.lines,
              bgColor: scheme.primaryFixed.withValues(alpha: 0.55),
              tagColor: AppColors.stageReadingInk,
            ),
            const SizedBox(height: 6),
            _HalfGuaRow(
              tag: '下${lower.name}',
              lines: lower.lines,
              bgColor: AppColors.masteredBg,
              tagColor: AppColors.stageSymbolsInk,
            ),
          ],
        ),
      ),
    );
  }
}

class _HalfGuaRow extends StatelessWidget {
  final String tag;
  final List<bool> lines;
  final Color bgColor;
  final Color tagColor;

  const _HalfGuaRow({
    required this.tag,
    required this.lines,
    required this.bgColor,
    required this.tagColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 38,
            child: Text(
              tag,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: tagColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          TrigramLinesView(lines: lines, width: 80, height: 7, gap: 5),
        ],
      ),
    );
  }
}

/// 查表与课前卡里的「八经卦与成卦」图谱：8 个三爻卡片 + 六爻拆上下卦示例。
class BaGuaAtlasChart extends StatelessWidget {
  const BaGuaAtlasChart({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: baGuaList.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.48,
          ),
          itemBuilder: (context, index) {
            final info = baGuaList[index];
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.25),
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        info.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: ShapeDecoration(
                          color: info.isYang
                              ? AppColors.learningBg
                              : scheme.surfaceContainer,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          '${info.nature} · ${info.wuXing}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ],
                  ),
                  TrigramLinesView(
                    lines: info.lines,
                    width: 64,
                    height: 6,
                    gap: 4.5,
                  ),
                  Text(
                    info.mnemonic,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.learningBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.2)),
          ),
          child: Text(
            '成卦示例：上三爻为离（火 ☲）、下三爻为乾（天 ☰），先念上卦再念下卦，合称「火天大有」。8 上卦 × 8 下卦 = 64 卦。',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: scheme.primary,
              height: 1.45,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// 查表与课前卡里的「纳甲装地支」图谱：阳卦顺排、阴卦逆排分组对照。
class NaJiaAtlasChart extends StatelessWidget {
  const NaJiaAtlasChart({super.key});

  @override
  Widget build(BuildContext context) {
    final yangList = [for (final g in baGuaList) if (g.isYang) g];
    final yinList = [for (final g in baGuaList) if (!g.isYang) g];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NaJiaGroupCard(
          title: '四阳卦 · 隔位顺排（子寅辰午申戌）',
          accentBg: AppColors.learningBg,
          items: yangList,
        ),
        const SizedBox(height: 10),
        _NaJiaGroupCard(
          title: '四阴卦 · 隔位逆排（未巳卯丑亥酉）',
          accentBg: AppColors.masteredBg,
          items: yinList,
        ),
      ],
    );
  }
}

class _NaJiaGroupCard extends StatelessWidget {
  final String title;
  final Color accentBg;
  final List<BaGuaInfo> items;

  const _NaJiaGroupCard({
    required this.title,
    required this.accentBg,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accentBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Row(
              children: [
                TrigramLinesView(
                  lines: items[i].lines,
                  width: 30,
                  height: 3.5,
                  gap: 2.5,
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 56,
                  child: Text(
                    items[i].fullLabel,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '下 ${items[i].innerZhi.join(' ')}  ·  上 ${items[i].outerZhi.join(' ')}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
