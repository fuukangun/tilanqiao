import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state/privacy_providers.dart';
import '../theme/app_theme.dart';
import '../ui/pages/about_page.dart';
import '../ui/pages/categories_page.dart';
import '../ui/pages/entry_page.dart';
import '../ui/pages/export_page.dart';
import '../ui/pages/home_page.dart';
import '../ui/pages/import_page.dart';
import '../ui/pages/privacy_pin_page.dart';
import '../ui/pages/privacy_reset_page.dart';
import '../ui/pages/report_page.dart';
import '../ui/pages/settings_page.dart';
import '../ui/pages/transaction_detail_page.dart';
import '../ui/pages/transactions_page.dart';
import '../ui/pages/unlock_page.dart';
import '../ui/pages/widget_guide_page.dart';
import '../ui/pages/widget_preview_page.dart';
import '../ui/widgets/app_shell.dart';
import '../ui/widgets/privacy_cover_reveal.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

class _PrivacyRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// 路由约定：常驻页走 ShellRoute（保留底部导航），
/// 二级页一律 `push` 全屏，弹层一律 `showModalBottomSheet` / `showDialog`。
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _PrivacyRefreshNotifier();
  // 只在「是否需要门禁」变化时刷新路由。
  // 若每次状态变更都刷新，设置/修改密码保存后触发的状态更新会重建当前页面，
  // 页面 State 被丢弃，保存完成后的返回导航就失效了。
  ref.listen<PrivacyState>(privacyControllerProvider, (previous, next) {
    if (previous?.locked != next.locked) refresh.notify();
  });
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final privacy = ref.read(privacyControllerProvider);
      final path = state.uri.path;
      final resetPin = path == '/privacy/pin' &&
          state.uri.queryParameters['mode'] == 'reset';

      if (path == '/unlock') {
        return privacy.locked ? null : ref.read(pendingLocationProvider);
      }
      if (path == '/privacy/reset' || resetPin) return null;
      if (!privacy.locked) return null;

      ref.read(pendingLocationProvider.notifier).state = state.uri.toString();
      return '/unlock';
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.toString(), child: child),
        routes: [
          GoRoute(path: '/home', builder: (context, state) => const HomePage()),
          GoRoute(
            path: '/transactions',
            builder: (context, state) => const TransactionsPage(),
          ),
          GoRoute(
              path: '/report', builder: (context, state) => const ReportPage()),
          GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsPage()),
        ],
      ),
      GoRoute(
        path: '/unlock',
        builder: (context, state) => const PrivacyCoverReveal(
          child: UnlockPage(),
        ),
      ),
      GoRoute(
        path: '/privacy/reset',
        builder: (context, state) => const PrivacyCoverReveal(
          child: PrivacyResetPage(),
        ),
      ),
      GoRoute(
        path: '/privacy/pin',
        builder: (context, state) => PrivacyCoverReveal(
          child: PrivacyPinPage(
            mode: pinPageModeFrom(state.uri.queryParameters['mode'] ?? 'setup'),
          ),
        ),
      ),
      GoRoute(path: '/entry', builder: (context, state) => const EntryPage()),
      GoRoute(
        path: '/transaction/:id',
        builder: (context, state) => TransactionDetailPage(
          id: state.pathParameters['id']!,
          startInEdit: state.uri.queryParameters['edit'] == '1',
        ),
      ),
      GoRoute(
        path: '/categories',
        builder: (context, state) => CategoriesPage(
          focusId: state.uri.queryParameters['focus'],
        ),
      ),
      GoRoute(path: '/export', builder: (context, state) => const ExportPage()),
      GoRoute(path: '/import', builder: (context, state) => const ImportPage()),
      GoRoute(path: '/about', builder: (context, state) => const AboutPage()),
      // 桌面小组件：引导页与预览页都是全屏二级页，不保留底部导航。
      GoRoute(
        path: '/widget/guide',
        builder: (context, state) => const WidgetGuidePage(),
      ),
      GoRoute(
        path: '/widget/preview',
        builder: (context, state) => const WidgetPreviewPage(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      backgroundColor: AppPalette.of(context).bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '页面不存在',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppPalette.of(context).ink,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.go('/home'),
              child: const Text('返回首页'),
            ),
          ],
        ),
      ),
    ),
  );
});
