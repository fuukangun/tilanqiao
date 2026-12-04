import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'core/formatters.dart';
import 'router/app_router.dart';
import 'state/app_providers.dart';
import 'state/privacy_providers.dart';
import 'state/widget_providers.dart';
import 'state/widget_sync.dart';
import 'theme/app_theme.dart';
import 'ui/widgets/undo_toast.dart';

class TilanqiaoApp extends ConsumerStatefulWidget {
  const TilanqiaoApp({super.key});

  @override
  ConsumerState<TilanqiaoApp> createState() => _TilanqiaoAppState();
}

class _TilanqiaoAppState extends ConsumerState<TilanqiaoApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(privacyControllerProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      controller.markBackground();
    } else if (state == AppLifecycleState.resumed) {
      controller.evaluateResume();
      if (!controller.locked) {
        ref.read(privacyRepositoryProvider).hideCover();
      }
      _syncCurrentMonth();
    }
  }

  /// 回前台时先物化当月预算，再切月份键，保证首页切到新月份时
  /// 已经有记录（若配了默认预算），不会闪一下「未设置」。
  Future<void> _syncCurrentMonth() async {
    final key = formatMonthKey(DateTime.now());
    try {
      await ref.read(repositoryProvider).ensureMonthBudget(key);
    } catch (_) {
      // 物化失败不阻塞回前台，下次再试
    }
    if (!mounted) return;
    if (ref.read(currentMonthKeyProvider) != key) {
      ref.read(currentMonthKeyProvider.notifier).state = key;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeBootstrapProvider);
    // 挂载桌面小组件的快照推送：监听数据变更、金额开关与跨月，
    // 冷启动时立刻推一次。没有小组件实例时它什么也不做。
    ref.watch(widgetSettingsBootstrapProvider);
    ref.watch(widgetSyncProvider);
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: [
            if (child != null) child,
            UndoToastOverlay(
              onOpen: (id) => router.push('/transaction/$id'),
            ),
          ],
        );
      },
    );
  }
}
