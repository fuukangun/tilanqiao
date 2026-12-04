import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../state/widget_providers.dart';
import '../../theme/app_theme.dart';
import '../sheets/budget_sheet.dart';
import '../widgets/app_snack.dart';
import '../widgets/budget_card.dart';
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

    // 预算跟随「当月」，与结余卡同一个月；回前台跨月时 key 会被刷新。
    final budgetKey = ref.watch(currentMonthKeyProvider);
    final budgetAsync = ref.watch(monthBudgetProvider(budgetKey));
    final budgetRecord = budgetAsync.asData?.value;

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
            // 预算卡自带 12dp 上间距，这里不再叠加，保持 FR-28 的 12dp 收敛。
            BudgetCard(
              record: budgetRecord,
              loading: budgetAsync.isLoading,
              expenseCents: expense,
              onTap: () => _editMonthBudget(
                context,
                ref,
                budgetKey,
                budgetRecord,
              ),
            ),
            // 一次性引导条：只在「没关过」且「桌面还没有小组件」时出现。
            if (_shouldShowWidgetHint(ref)) _WidgetHintBar(ref: ref),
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

/// 引导条的显示条件。抽成函数是为了让 build 里那行 `if` 保持一行、读起来不费劲。
///
/// 两个 provider 都是异步的：加载中一律不显示，避免「先闪一下再消失」。
bool _shouldShowWidgetHint(WidgetRef ref) {
  final dismissed = ref.watch(widgetHintDismissedProvider).asData?.value;
  if (dismissed == null || dismissed) return false;
  final count = ref.watch(widgetInstanceCountProvider).asData?.value;
  return count == 0;
}

/// 首页一次性提示条「把橘座放到桌面」。
///
/// 关掉后写 `pet_widget_hint_dismissed = 1`，重启不再出现；
/// 点击进入 P36 引导页，而不是直接弹系统添加框——先让用户看懂这是什么。
class _WidgetHintBar extends StatelessWidget {
  final WidgetRef ref;

  const _WidgetHintBar({required this.ref});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: palette.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => context.push('/widget/guide'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                Icon(Icons.widgets_outlined, size: 18, color: palette.brand),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '把橘座放到桌面',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.brand,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '预算当口粮，花超了它会撑爆',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.brand.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: palette.muted,
                  tooltip: '不再提示',
                  onPressed: () async {
                    await ref.read(repositoryProvider).dismissWidgetHint();
                    ref.invalidate(widgetHintDismissedProvider);
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 打开「本月预算」弹层并落库。提示统一走 [showAppSnack]，
/// 避免默认 SnackBar 压在底部导航浮层上。
Future<void> _editMonthBudget(
  BuildContext context,
  WidgetRef ref,
  String monthKey,
  MonthBudget? record,
) async {
  final result = await showBudgetSheet(
    context,
    mode: BudgetSheetMode.currentMonth,
    monthKey: monthKey,
    // cleared 记录代表「明确不设」，弹层里不该回填成 0。
    initialCents:
        (record == null || record.isCleared) ? null : record.effectiveCents,
  );
  if (result == null) return;

  final repository = ref.read(repositoryProvider);
  if (result.cleared) {
    await repository.clearMonthBudget(monthKey);
    if (!context.mounted) return;
    showAppSnack(context, '已清除本月预算');
  } else {
    await repository.setMonthBudget(monthKey, result.amountCents!);
    if (!context.mounted) return;
    showAppSnack(context, '预算已更新');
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
