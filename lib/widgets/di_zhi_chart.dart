import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// 地支的阴阳和五行取象。阳支在左，阴支在右。土有两阳两阴。
///
/// 生肖图标来自 Wikimedia Commons「Chinese zodiac icons」。
/// 虎兔鼠牛蛇马羊为公有领域；龙、鸡、狗、猪、猴为 CC BY-SA 3.0。
///
/// [branches] 只画这些地支所在的行；空着画全部十二支。
class DiZhiYinYangChart extends StatelessWidget {
  final Set<String> branches;

  const DiZhiYinYangChart({super.key, this.branches = const {}});

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final row in _rows)
        if (branches.isEmpty ||
            row.names.any((name) => branches.contains(name)))
          row,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(
              child: _PolarityPill(
                color: Color(0xFFE0923A),
                label: '阳 · 外放、刚强',
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _PolarityPill(
                color: Color(0xFF7DAA62),
                label: '阴 · 内敛、柔和',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _ElementRow(row: rows[i]),
        ],
      ],
    );
  }
}

class _PolarityPill extends StatelessWidget {
  final Color color;
  final String label;

  const _PolarityPill({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            height: 1.1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ElementRow extends StatelessWidget {
  final _Row row;

  const _ElementRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final tall = row.yang.length > 1 || row.yin.length > 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF3),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: tall ? 112 : 76,
          child: Row(
            children: [
              ColoredBox(
                color: row.face,
                child: SizedBox(
                  width: 56,
                  child: Center(
                    child: Text(
                      row.element,
                      style: const TextStyle(
                        color: Color(0xFF3D2914),
                        fontSize: 26,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _Side(row: row, branches: row.yang),
              ),
              Center(
                child: Container(
                  width: 2,
                  height: tall ? 64 : 36,
                  color: row.ink.withValues(alpha: 0.45),
                ),
              ),
              Expanded(
                child: _Side(row: row, branches: row.yin),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  final _Row row;
  final List<_Branch> branches;

  const _Side({required this.row, required this.branches});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < branches.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _BranchLine(row: row, branch: branches[i]),
          ],
        ],
      ),
    );
  }
}

class _BranchLine extends StatelessWidget {
  final _Row row;
  final _Branch branch;

  const _BranchLine({required this.row, required this.branch});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ExcludeSemantics(child: _ZodiacIcon(branch.asset)),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                branch.name,
                style: TextStyle(
                  color: row.ink,
                  fontSize: 20,
                  height: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                branch.animal,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF8A7568),
                  fontSize: 11,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ZodiacIcon extends StatelessWidget {
  final String asset;

  const _ZodiacIcon(this.asset);

  @override
  Widget build(BuildContext context) {
    const size = 38.0;
    final child = asset.endsWith('.svg')
        ? SvgPicture.asset(asset, width: size, height: size)
        : Image.asset(
            asset,
            width: size,
            height: size,
            filterQuality: FilterQuality.medium,
          );
    return SizedBox(width: size, height: size, child: child);
  }
}

class _Branch {
  final String name;
  final String animal;
  final String asset;

  const _Branch(this.name, this.animal, this.asset);
}

class _Row {
  final String element;
  final Color face;
  final Color ink;
  final List<_Branch> yang;
  final List<_Branch> yin;

  const _Row(this.element, this.face, this.ink, this.yang, this.yin);

  Iterable<String> get names => [
    for (final branch in [...yang, ...yin]) branch.name,
  ];
}

const _rows = [
  _Row(
    '木',
    Color(0xFF6FB45C),
    Color(0xFF2E7A34),
    [_Branch('寅', '虎', 'assets/images/zodiac/tiger.svg')],
    [_Branch('卯', '兔', 'assets/images/zodiac/rabbit.svg')],
  ),
  _Row(
    '火',
    Color(0xFFFC6048),
    Color(0xFFD23B28),
    [_Branch('午', '马', 'assets/images/zodiac/horse.svg')],
    [_Branch('巳', '蛇', 'assets/images/zodiac/snake.svg')],
  ),
  _Row(
    '土',
    Color(0xFFFCC424),
    Color(0xFFB8860B),
    [
      _Branch('辰', '龙', 'assets/images/zodiac/dragon.svg'),
      _Branch('戌', '狗', 'assets/images/zodiac/dog.svg'),
    ],
    [
      _Branch('丑', '牛', 'assets/images/zodiac/ox.svg'),
      _Branch('未', '羊', 'assets/images/zodiac/goat.svg'),
    ],
  ),
  _Row(
    '金',
    Color(0xFFE4DCC8),
    Color(0xFF8A6840),
    [_Branch('申', '猴', 'assets/images/zodiac/monkey.png')],
    [_Branch('酉', '鸡', 'assets/images/zodiac/rooster.png')],
  ),
  _Row(
    '水',
    Color(0xFF50B8E4),
    Color(0xFF1A86B0),
    [_Branch('子', '鼠', 'assets/images/zodiac/rat.svg')],
    [_Branch('亥', '猪', 'assets/images/zodiac/boar.svg')],
  ),
];
