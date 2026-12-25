import 'package:flutter/material.dart';

import '../services/learning_analytics.dart';
import 'tactile.dart';

/// 首次说明。拒绝后仍可正常学习。
Future<void> showAnalyticsConsentDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const _AnalyticsConsentDialog(),
  );
}

class _AnalyticsConsentDialog extends StatelessWidget {
  const _AnalyticsConsentDialog();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return foldSafeDialog(
      AlertDialog(
        title: const Text('要不要帮忙看看大家卡在哪'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '爻爻爻想知道大多数人在哪一课、哪条知识点和哪种题型上更容易错，以及练习做到哪里会离开。这些结果只用来改知识图谱和题目。',
              ),
              const SizedBox(height: 12),
              const Text(
                '如果同意，应用会上传匿名记录：课的编号、知识点编号、题型、对错、作答用时，以及这次练习是打完了还是中途离开。有的题目会带上这一题用到的干支或卦名。',
              ),
              const SizedBox(height: 12),
              const Text('不会上传姓名、手机号或设备标识。每台安装用一个随机编号，对不上你是谁。'),
              const SizedBox(height: 12),
              const Text('不同意也可以正常学习。以后可以在「我的」里关掉，并清除已经记下的记录。'),
              const SizedBox(height: 12),
              Text(
                '隐私政策：liuyao.loopshen.top/privacy-policy',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.primary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await LearningAnalytics.instance.decline();
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('先不参与'),
          ),
          FilledButton(
            onPressed: () async {
              await LearningAnalytics.instance.accept();
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('同意并参与'),
          ),
        ],
      ),
    );
  }
}
