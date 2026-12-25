import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/chapters_screen.dart';
import 'services/fold_regions.dart';
import 'services/learning_analytics.dart';
import 'services/sfx_service.dart';
import 'services/storage_service.dart';
import 'services/study_reminder.dart';
import 'services/study_widget.dart';
import 'services/sync/sync_engine.dart';
import 'services/tip_jar.dart';
import 'theme/app_theme.dart';
import 'widgets/tactile.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 先完成旧数据迁移，再进入界面
  await StorageService.initialize();
  try {
    await StudyReminder.instance.initialize();
    StorageService.onCardsChanged = StudyReminder.instance.noteCardsChanged;
  } catch (e) {
    if (kDebugMode) {
      debugPrint('学习提醒初始化失败: $e');
    }
  }

  // 打开 App 时把连胜和今天是否已学写给桌面小组件。失败不影响进入。
  unawaited(StudyWidget.publishCurrent());

  unawaited(FoldRegions.start());

  runApp(const MyApp());

  // 启动后尝试同步与预热音效。失败不能挡住界面。
  unawaited(SfxService.instance.initialize());
  unawaited(SyncEngine.instance.sync());
  unawaited(StudyReminder.instance.refresh());
  unawaited(LearningAnalytics.instance.recoverAbandonedSession());
  unawaited(LearningAnalytics.instance.flush());
  unawaited(() async {
    try {
      await TipJarRecovery.start();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('打赏购买恢复失败: $e');
      }
    }
  }());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: StudyWidget.navigatorKey,
      title: '六爻学习 App',
      theme: buildAppTheme(),
      locale: const Locale('zh', 'CN'),
      builder: (context, child) {
        return ValueListenableBuilder<List<FoldRegion>>(
          valueListenable: FoldRegions.regions,
          builder: (context, regions, _) {
            final media = MediaQuery.of(context);
            final features = <DisplayFeature>[
              ...media.displayFeatures.where(
                (feature) =>
                    feature.type != DisplayFeatureType.fold &&
                    feature.type != DisplayFeatureType.cutout,
              ),
              for (final region in regions) region.toDisplayFeature(),
            ];
            return MediaQuery(
              data: media.copyWith(displayFeatures: features),
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh', 'CN')],
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    StudyWidget.listenForOpenMap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 回到前台时再试一次同步，失败静默
    if (state == AppLifecycleState.resumed) {
      unawaited(SyncEngine.instance.sync());
      unawaited(StudyReminder.instance.refresh());
      unawaited(LearningAnalytics.instance.resumeFromBackground());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(StudyReminder.instance.refresh());
      unawaited(LearningAnalytics.instance.markBackgrounded());
    }
  }

  @override
  Widget build(BuildContext context) {
    // 地图是唯一首页。复习、我的等入口都在地图顶栏。
    // 底部栏组件 AppBottomNav 保留在 widgets/tactile.dart，日后加功能可接回。
    return const Scaffold(body: AppBackground(child: ChaptersScreen()));
  }
}
