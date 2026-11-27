import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../dialogs/app_dialogs.dart';
import '../sheets/filter_sheet.dart';
import '../sheets/period_sheet.dart';
import '../widgets/common_widgets.dart';
import '../widgets/swipe_action_row.dart';
import '../widgets/transaction_row.dart';

/// P03 明细：月份分组 + 组合筛选 + 左滑编辑删除 + 搜索。
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (_searching) {
      _searchFocus.requestFocus();
    } else {
      _searchController.clear();
      _applyFilter(ref.read(filterProvider).copyWith(keyword: ''));
    }
  }

  void _applyFilter(FilterState next) {
    ref.read(filterProvider.notifier).state = next;
  }

  Future<void> _openFilter(FilterState current) async {
    final result = await showFilterSheet(context, initial: current);
    if (result != null && mounted) _applyFilter(result);
  }

  Future<void> _openPeriod(
    FilterState current,
    String monthKey,
    Set<String> monthsWithData,
  ) async {
    final parts = monthKey.split('-');
    final year = int.tryParse(parts.first) ?? DateTime.now().year;
    final month = int.tryParse(parts.last) ?? DateTime.now().month;
    final picked = await showPeriodSheet(
      context,
      year: year,
      month: month,
      monthsWithData: monthsWithData,
    );
    if (picked == null || !mounted) return;
    _applyFilter(current.copyWith(
      from: DateTime(picked.year, picked.month),
      to: DateTime(picked.year, picked.month + 1, 0),
    ));
  }

  Future<void> _delete(TransactionRecord record) async {
    final confirmed = await showDeleteTransactionDialog(context);
    if (!confirmed || !mounted) return;
    await ref.read(repositoryProvider).deleteTransaction(record.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('已删除这笔流水')));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final filter = ref.watch(filterProvider);
    final listAsync = ref.watch(filteredTransactionsProvider);
    final all =
        ref.watch(transactionsProvider).asData?.value ?? <TransactionRecord>[];
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? <CategoryRecord>[];

    final categoryMap = {for (final c in categories) c.id: c};
    final monthsWithData = {
      for (final item in all) monthKeyFromIso(item.occurredAt),
    };

    final list = listAsync.asData?.value ?? <TransactionRecord>[];

    // 按月份分组，保持 SQL 的倒序（Map 保序）。
    final groups = <String, List<TransactionRecord>>{};
    for (final item in list) {
      groups.putIfAbsent(monthKeyFromIso(item.occurredAt), () => []).add(item);
    }

    final rows = <Object>[];
    groups.forEach((key, items) {
      rows.add(key);
      rows.addAll(items);
    });

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child:
                  _searching ? _buildSearchBar(palette) : _buildHead(palette),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 0, 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: filter.type.isEmpty
                          ? '全部'
                          : (filter.type == typeExpense ? '支出' : '收入'),
                      active: filter.type.isNotEmpty,
                      onTap: () => _openFilter(filter),
                      onClear: () => _applyFilter(filter.copyWith(type: '')),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: filter.categoryIds.isEmpty
                          ? '分类'
                          : '分类 ${filter.categoryIds.length}',
                      active: filter.categoryIds.isNotEmpty,
                      onTap: () => _openFilter(filter),
                      onClear: () =>
                          _applyFilter(filter.copyWith(categoryIds: const [])),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: _rangeLabel(filter),
                      active: filter.from != null || filter.to != null,
                      onTap: () => _openFilter(filter),
                      onClear: () =>
                          _applyFilter(filter.copyWith(clearDates: true)),
                    ),
                    if (!filter.isEmpty) ...[
                      const SizedBox(width: 6),
                      _FilterChip(
                        label: '重置',
                        active: false,
                        onTap: () {
                          _searchController.clear();
                          _applyFilter(const FilterState());
                        },
                      ),
                    ],
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
            Expanded(
              child: listAsync.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : listAsync.hasError
                      ? EmptyState(
                          icon: Icons.error_outline_rounded,
                          message: '数据加载失败\n${listAsync.error}',
                          actionLabel: '重试',
                          onAction: () =>
                              ref.invalidate(filteredTransactionsProvider),
                        )
                      : rows.isEmpty
                          ? _buildEmpty(all.isEmpty)
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 110),
                              itemCount: rows.length,
                              itemBuilder: (context, index) {
                                final item = rows[index];
                                if (item is String) {
                                  final monthItems = groups[item]!;
                                  final income = monthItems
                                      .where((e) => e.type == typeIncome)
                                      .fold(0, (sum, e) => sum + e.amountCents);
                                  final expense = monthItems
                                      .where((e) => e.type == typeExpense)
                                      .fold(0, (sum, e) => sum + e.amountCents);
                                  return _GroupHead(
                                    label: formatMonthKeyLabel(item),
                                    income: income,
                                    expense: expense,
                                    onTap: () => _openPeriod(
                                        filter, item, monthsWithData),
                                  );
                                }
                                final record = item as TransactionRecord;
                                return SwipeActionRow(
                                  key: ValueKey('swipe-${record.id}'),
                                  onEdit: () => context
                                      .push('/transaction/${record.id}?edit=1'),
                                  onDelete: () => _delete(record),
                                  child: TransactionRow(
                                    transaction: record,
                                    category: categoryMap[record.categoryId],
                                    compact: true,
                                    onTap: () => context
                                        .push('/transaction/${record.id}'),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHead(AppPalette palette) {
    return ScreenHead(
      title: Text(
        '明细',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: palette.ink,
          letterSpacing: -0.3,
        ),
      ),
      trailing: SquareIconButton(
        icon: Icons.search_rounded,
        semanticLabel: '搜索',
        onTap: _toggleSearch,
      ),
    );
  }

  Widget _buildSearchBar(AppPalette palette) {
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 16, color: palette.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      style: TextStyle(fontSize: 13, color: palette.ink),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: '搜索备注或分类名',
                        hintStyle:
                            TextStyle(fontSize: 13, color: palette.muted),
                      ),
                      onChanged: (value) => _applyFilter(
                        ref.read(filterProvider).copyWith(keyword: value),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: _toggleSearch,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: palette.muted,
              textStyle: const TextStyle(fontSize: 12),
            ),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(bool noDataAtAll) {
    if (noDataAtAll) {
      return EmptyState(
        message: '还没有记录\n先记下第一笔吧',
        actionLabel: '去记一笔',
        onAction: () => context.push('/entry'),
      );
    }
    return EmptyState(
      icon: Icons.filter_alt_off_outlined,
      message: '没有符合条件的流水',
      actionLabel: '重置筛选',
      onAction: () {
        _searchController.clear();
        _applyFilter(const FilterState());
      },
    );
  }

  String _rangeLabel(FilterState filter) {
    if (filter.from == null && filter.to == null) return '时间';
    final from = filter.from;
    final to = filter.to;
    if (from != null && to != null) {
      final sameMonth = from.year == to.year && from.month == to.month;
      final isWholeMonth = from.day == 1 && to.day >= 28;
      if (sameMonth && isWholeMonth) return '${from.month}月';
      return '${from.month}/${from.day}–${to.month}/${to.day}';
    }
    return '时间';
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
            EdgeInsets.fromLTRB(11, 6, active && onClear != null ? 6 : 9, 6),
        decoration: BoxDecoration(
          color: active ? palette.brandSoft : palette.card,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          border: Border.all(
            color:
                active ? AppColors.brand.withValues(alpha: 0.45) : palette.line,
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: active ? AppColors.brand : const Color(0xFF66738A),
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            const SizedBox(width: 3),
            if (active && onClear != null)
              GestureDetector(
                onTap: onClear,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.close_rounded,
                      size: 12, color: AppColors.brand),
                ),
              )
            else
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 13, color: palette.muted),
          ],
        ),
      ),
    );
  }
}

class _GroupHead extends StatelessWidget {
  final String label;
  final int income;
  final int expense;
  final VoidCallback onTap;

  const _GroupHead({
    required this.label,
    required this.income,
    required this.expense,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
            const Spacer(),
            Text(
              '收入 ${formatCents(income)} · 支出 ${formatCents(expense)}',
              style: TextStyle(fontSize: 10, color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
