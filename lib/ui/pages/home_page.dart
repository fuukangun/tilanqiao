import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/transaction_row.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final transactionsAsync = ref.watch(transactionsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final month = ref.watch(currentMonthProvider);

    final categories = categoriesAsync.asData?.value ?? <CategoryRecord>[];
    final transactions =
        transactionsAsync.asData?.value ?? <TransactionRecord>[];
    final monthlyKey = formatMonthKey(month);
    final monthly = transactions
        .where((item) => monthKeyFromIso(item.occurredAt) == monthlyKey)
        .toList();
    final income = monthly
        .where((item) => item.type == typeIncome)
        .fold(0, (sum, item) => sum + item.amountCents);
    final expense = monthly
        .where((item) => item.type == typeExpense)
        .fold(0, (sum, item) => sum + item.amountCents);
    final balance = income - expense;
    final recent = transactions.take(5).toList();
    final now = DateTime.now();

    CategoryRecord? findCategory(String id) {
      for (final category in categories) {
        if (category.id == id) return category;
      }
      return null;
    }

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          children: [
            ScreenHead(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${now.month}月${now.day}日 星期${_weekdays[now.weekday - 1]}',
                    style: TextStyle(fontSize: 11, color: palette.muted),
                  ),
                  Text(
                    appName,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                      letterSpacing: -0.3,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
              trailing: SquareIconButton(
                icon: Icons.settings_outlined,
                semanticLabel: '设置',
                onTap: () => context.go('/settings'),
              ),
            ),
            const SizedBox(height: 10),
            _BalanceCard(
              balance: balance,
              income: income,
              expense: expense,
              palette: palette,
              onTap: () => context.go('/report'),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => context.push('/entry'),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('记一笔'),
            ),
            SectionTitle(
              '最近记录',
              trailingWidget: TextButton(
                onPressed: () => context.go('/transactions'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  foregroundColor: palette.muted,
                  textStyle: const TextStyle(fontSize: 11),
                ),
                child: const Text('查看全部 ›'),
              ),
            ),
            if (transactionsAsync.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (transactionsAsync.hasError)
              EmptyState(
                icon: Icons.error_outline_rounded,
                message: '数据加载失败\n${transactionsAsync.error}',
                actionLabel: '重试',
                onAction: () => ref.invalidate(transactionsProvider),
              )
            else if (recent.isEmpty)
              EmptyState(
                message: '还没有记录\n先记下第一笔吧',
                actionLabel: '记一笔',
                onAction: () => context.push('/entry'),
              )
            else
              for (final item in recent)
                TransactionRow(
                  transaction: item,
                  category: findCategory(item.categoryId),
                  onTap: () => context.push('/transaction/${item.id}'),
                ),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final int balance;
  final int income;
  final int expense;
  final AppPalette palette;
  final VoidCallback onTap;

  const _BalanceCard({
    required this.balance,
    required this.income,
    required this.expense,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = palette.isDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xFF1B2436), Color(0xFF161E2C)]
                  : const [Color(0xFFF0F5FF), Color(0xFFF8FAFF)],
            ),
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: isDark ? const Color(0xFF2A3650) : const Color(0xFFDDE8FF),
              width: 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '本月结余',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? const Color(0xFF8E9AAB)
                      : const Color(0xFF6E7E9A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '¥${formatCents(balance)}',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                  letterSpacing: -0.5,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _MiniAmount(label: '收入', cents: income, color: palette.inc),
                  const SizedBox(width: 20),
                  _MiniAmount(label: '支出', cents: expense, color: palette.exp),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniAmount extends StatelessWidget {
  final String label;
  final int cents;
  final Color color;

  const _MiniAmount(
      {required this.label, required this.cents, required this.color});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: palette.muted)),
        const SizedBox(height: 2),
        Text(
          '¥${formatCents(cents)}',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }
}
