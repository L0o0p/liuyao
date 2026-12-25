import 'package:flutter/material.dart';

import '../data/atlas_tables.dart';
import '../theme/app_theme.dart';
import 'atlas_table_view.dart';
import 'tactile.dart';

/// 一课开始前先看本课的对照表和口诀。和教学卡同一布局，讲的是一整课。
class LessonIntroCard extends StatelessWidget {
  final String badge;
  final String title;
  final String subtitle;
  final List<AtlasTable> tables;
  final String mnemonic;
  final VoidCallback onContinue;

  const LessonIntroCard({
    super.key,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.tables,
    required this.mnemonic,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showTableTitles = tables.length > 1;
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 520;
    // 外屏横屏很矮，图示和口诀并排，开始按钮上方还能看到口诀。
    final split = compact && size.width > size.height;
    final tableCard = TactileCard(
      padding: EdgeInsets.all(compact ? 12 : 20),
      shadowColor: AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Pill(
              label: badge,
              icon: Icons.auto_awesome,
              background: scheme.secondaryContainer,
              foreground: scheme.onSecondaryContainer,
              border: scheme.secondary.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
          SizedBox(height: compact ? 8 : 16),
          for (final table in tables) ...[
            if (showTableTitles) ...[
              SectionTitle(title: table.title),
              const SizedBox(height: 8),
            ],
            AtlasTableView(table: table),
            SizedBox(height: compact ? 8 : 16),
          ],
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          compact ? 8 : 12,
          16,
          compact ? 8 : 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: split
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: tableCard),
                          const SizedBox(width: 12),
                          Expanded(
                            child: MnemonicCard(title: '口诀', text: mnemonic),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          tableCard,
                          const SizedBox(height: 12),
                          MnemonicCard(title: '口诀', text: mnemonic),
                        ],
                      ),
              ),
            ),
            SizedBox(height: compact ? 8 : 16),
            FoldClearance(
              child: TactileButton(
                label: '开始',
                trailingIcon: Icons.arrow_forward,
                large: true,
                onPressed: onContinue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
