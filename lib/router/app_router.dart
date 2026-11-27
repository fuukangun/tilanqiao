import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import '../ui/pages/about_page.dart';
import '../ui/pages/categories_page.dart';
import '../ui/pages/entry_page.dart';
import '../ui/pages/export_page.dart';
import '../ui/pages/home_page.dart';
import '../ui/pages/import_page.dart';
import '../ui/pages/report_page.dart';
import '../ui/pages/settings_page.dart';
import '../ui/pages/transaction_detail_page.dart';
import '../ui/pages/transactions_page.dart';
import '../ui/widgets/app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// 路由约定：常驻页走 ShellRoute（保留底部导航），
/// 二级页一律 `push` 全屏，弹层一律 `showModalBottomSheet` / `showDialog`。
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/home',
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
