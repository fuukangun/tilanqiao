import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'router/app_router.dart';
import 'state/app_providers.dart';
import 'state/privacy_providers.dart';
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
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeBootstrapProvider);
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
