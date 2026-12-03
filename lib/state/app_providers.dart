import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/budget.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/result.dart';
import '../data/app_repository.dart';
import '../data/database.dart';
import '../data/models.dart';

final repositoryProvider = Provider<AppRepository>((ref) {
  return AppRepository();
});

/// 数据库变更信号：任何写操作后自动让依赖它的查询重新执行。
///
/// 不能直接把 [AppDatabase.changes] 这个进程内单例交给
/// `ChangeNotifierProvider`：容器销毁时 Riverpod 会 dispose 它，而单例是
/// 全局的，之后所有写入通知都会静默失效（widget 测试里第二次 pump 就会
/// 抛 "A DbChangeNotifier was used after being disposed"）。这里转接一层，
/// 让被 dispose 的只是每次容器自己的中继对象。
final dbChangesProvider =
    ChangeNotifierProvider<DbChangeRelay>((ref) => DbChangeRelay());

class DbChangeRelay extends ChangeNotifier {
  DbChangeRelay() {
    _source.addListener(notifyListeners);
  }

  final DbChangeNotifier _source = AppDatabase.instance.changes;

  @override
  void dispose() {
    _source.removeListener(notifyListeners);
    super.dispose();
  }
}

class FilterState {
  final String type;
  final List<String> categoryIds;
  final DateTime? from;
  final DateTime? to;
  final String keyword;

  const FilterState({
    this.type = '',
    this.categoryIds = const [],
    this.from,
    this.to,
    this.keyword = '',
  });

  bool get isEmpty =>
      type.isEmpty &&
      categoryIds.isEmpty &&
      from == null &&
      to == null &&
      keyword.isEmpty;

  int get activeCount {
    var count = 0;
    if (type.isNotEmpty) count++;
    if (categoryIds.isNotEmpty) count++;
    if (from != null || to != null) count++;
    if (keyword.isNotEmpty) count++;
    return count;
  }

  FilterState copyWith({
    String? type,
    List<String>? categoryIds,
    DateTime? from,
    DateTime? to,
    String? keyword,
    bool clearDates = false,
  }) {
    return FilterState(
      type: type ?? this.type,
      categoryIds: categoryIds ?? this.categoryIds,
      from: clearDates ? null : (from ?? this.from),
      to: clearDates ? null : (to ?? this.to),
      keyword: keyword ?? this.keyword,
    );
  }
}

final filterProvider = StateProvider<FilterState>((ref) => const FilterState());

final currentMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

/// 首页预算用的月份键。回前台跨月时由 [TilanqiaoApp] 更新。
final currentMonthKeyProvider =
    StateProvider<String>((ref) => formatMonthKey(DateTime.now()));

/// 某个月的预算记录（含 `cleared` 标记），null 表示从未设置。
final monthBudgetProvider =
    FutureProvider.family<MonthBudget?, String>((ref, monthKey) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).monthBudget(monthKey);
});

/// 设置页展示用的默认每月预算，null 表示未设置。
final defaultBudgetProvider = FutureProvider<int?>((ref) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).getDefaultBudgetCents();
});

final transactionsProvider =
    FutureProvider<List<TransactionRecord>>((ref) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).transactions();
});

final filteredTransactionsProvider =
    FutureProvider<List<TransactionRecord>>((ref) async {
  ref.watch(dbChangesProvider);
  final filter = ref.watch(filterProvider);
  return ref.read(repositoryProvider).transactions(
        type: filter.type.isEmpty ? null : filter.type,
        categoryIds: filter.categoryIds.isEmpty ? null : filter.categoryIds,
        fromIso: filter.from == null ? null : toIsoWithOffset(filter.from!),
        toIso: filter.to == null
            ? null
            : toIsoWithOffset(DateTime(
                filter.to!.year, filter.to!.month, filter.to!.day, 23, 59, 59)),
        keyword: filter.keyword.isEmpty ? null : filter.keyword,
      );
});

final categoriesProvider = FutureProvider<List<CategoryRecord>>((ref) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).categories();
});

/// 单笔流水（P05 详情）：随数据库变更自动重新查询。
final transactionByIdProvider =
    FutureProvider.family<TransactionRecord?, String>((ref, id) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).transactionById(id);
});

final categoryUsageProvider = FutureProvider<Map<String, int>>((ref) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).categoryUsageCounts();
});

/// P11 导出前的统计预览。
final exportPreviewProvider =
    FutureProvider<AppResult<ExportPreview>>((ref) async {
  ref.watch(dbChangesProvider);
  return ref.read(repositoryProvider).previewExport();
});

class EntryDraft {
  final String type;
  final String amountText;
  final String categoryId;
  final String note;
  final String occurredAt;

  const EntryDraft({
    this.type = typeExpense,
    this.amountText = '',
    this.categoryId = '',
    this.note = '',
    this.occurredAt = '',
  }) : assert(type == typeExpense || type == typeIncome);

  EntryDraft copyWith({
    String? type,
    String? amountText,
    String? categoryId,
    String? note,
    String? occurredAt,
  }) {
    return EntryDraft(
      type: type ?? this.type,
      amountText: amountText ?? this.amountText,
      categoryId: categoryId ?? this.categoryId,
      note: note ?? this.note,
      occurredAt: occurredAt ?? this.occurredAt,
    );
  }

  factory EntryDraft.fromTransaction(TransactionRecord record) {
    return EntryDraft(
      type: record.type,
      amountText: (record.amountCents / 100).toStringAsFixed(2),
      categoryId: record.categoryId,
      note: record.note ?? '',
      occurredAt: record.occurredAt,
    );
  }
}

final entryDraftProvider = StateProvider<EntryDraft>((ref) {
  return EntryDraft(occurredAt: nowIso());
});

/// 保存成功后的撤销状态（P16），5 秒内可撤销。
class UndoState {
  final TransactionRecord? record;
  final CategoryRecord? category;
  final DateTime? expiresAt;

  const UndoState({this.record, this.category, this.expiresAt});

  bool get isActive => record != null;
}

final undoProvider = StateProvider<UndoState>((ref) => const UndoState());

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

final themeBootstrapProvider = FutureProvider<void>((ref) async {
  final value = await ref.read(repositoryProvider).getTheme();
  ref.read(themeModeProvider.notifier).state = switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

String themeModeToString(ThemeMode mode) => switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

// ---------------------------------------------------------------------------
// 报表聚合（P07）
// ---------------------------------------------------------------------------

class CategoryStat {
  final String categoryId;
  final int amountCents;
  final double ratio;

  const CategoryStat({
    required this.categoryId,
    required this.amountCents,
    required this.ratio,
  });
}

class ReportData {
  final int year;
  final int month;
  final int income;
  final int expense;
  final int balance;
  final int prevExpense;
  final List<CategoryStat> topCategories;

  const ReportData({
    required this.year,
    required this.month,
    required this.income,
    required this.expense,
    required this.balance,
    required this.prevExpense,
    required this.topCategories,
  });

  double get expenseDelta {
    if (prevExpense == 0) return expense == 0 ? 0 : 1;
    return (expense - prevExpense) / prevExpense;
  }
}

/// 报表参数：年份 + 月份，与首页月份共用同一份数据源。
class ReportPeriod {
  final int year;
  final int month;

  const ReportPeriod({required this.year, required this.month});

  ReportPeriod shift(int delta) {
    final date = DateTime(year, month + delta);
    return ReportPeriod(year: date.year, month: date.month);
  }

  ReportPeriod copyWith({int? year, int? month}) =>
      ReportPeriod(year: year ?? this.year, month: month ?? this.month);
}

final reportPeriodProvider = StateProvider<ReportPeriod>((ref) {
  final now = DateTime.now();
  return ReportPeriod(year: now.year, month: now.month);
});

final reportProvider = FutureProvider<ReportData>((ref) async {
  final transactions = await ref.watch(transactionsProvider.future);
  final period = ref.watch(reportPeriodProvider);

  var income = 0;
  var expense = 0;
  final categoryTotals = <String, int>{};
  for (final item in transactions) {
    final date = parseIso(item.occurredAt).toLocal();
    if (date.year != period.year || date.month != period.month) continue;
    if (item.isExpense) {
      expense += item.amountCents;
      categoryTotals[item.categoryId] =
          (categoryTotals[item.categoryId] ?? 0) + item.amountCents;
    } else {
      income += item.amountCents;
    }
  }

  final prev = DateTime(period.year, period.month - 1);
  var prevExpense = 0;
  for (final item in transactions) {
    final date = parseIso(item.occurredAt).toLocal();
    if (date.year != prev.year ||
        date.month != prev.month ||
        !item.isExpense) {
      continue;
    }
    prevExpense += item.amountCents;
  }

  final sorted = categoryTotals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final top = sorted.take(5).map((entry) {
    return CategoryStat(
      categoryId: entry.key,
      amountCents: entry.value,
      ratio: expense == 0 ? 0 : entry.value / expense,
    );
  }).toList();

  return ReportData(
    year: period.year,
    month: period.month,
    income: income,
    expense: expense,
    balance: income - expense,
    prevExpense: prevExpense,
    topCategories: top,
  );
});

// ---------------------------------------------------------------------------
// 趋势时间轴（v1.5）：窗口 → 月实际 → 预算叠加，三层各自单一职责
// ---------------------------------------------------------------------------

/// 报表页唯一的时间轴来源：以选中月为右端的近 12 个月滚动窗口。
///
/// 是 `Provider` 而非 `FutureProvider`——窗口纯由 [reportPeriodProvider]
/// 推导，没有 IO。**折线与柱图都必须从这里取窗口**，这是两图同月数值
/// 不可能不一致的前提。
final monthWindowProvider = Provider<List<String>>((ref) {
  final period = ref.watch(reportPeriodProvider);
  return buildMonthWindow(formatMonthKey(DateTime(period.year, period.month)));
});

/// 窗口内每月的支出合计。消费趋势与预算趋势共用，只遍历一次流水。
///
/// 刻意**不**依赖预算表：预算读取失败时折线仍能正常渲染。
final expenseWindowProvider =
    FutureProvider<List<MonthExpensePoint>>((ref) async {
  final window = ref.watch(monthWindowProvider);
  final windowSet = window.toSet();
  final transactions = await ref.watch(transactionsProvider.future);

  final expenseByMonth = <String, int>{};
  for (final item in transactions) {
    if (!item.isExpense) continue;
    final key = monthKeyFromIso(item.occurredAt);
    if (!windowSet.contains(key)) continue;
    expenseByMonth[key] = (expenseByMonth[key] ?? 0) + item.amountCents;
  }

  return [
    for (final key in window)
      MonthExpensePoint(
        monthKey: key,
        year: int.parse(key.substring(0, 4)),
        month: int.parse(key.substring(5, 7)),
        expenseCents: expenseByMonth[key] ?? 0,
      ),
  ];
});

/// 预算 vs 实际：在 [expenseWindowProvider] 之上叠加预算，不重新聚合流水。
///
/// 仍 `watch(dbChangesProvider)`，保证改预算后柱图立即刷新；记流水由
/// `transactionsProvider` 自身的变化驱动。
final budgetTrendProvider =
    FutureProvider<List<MonthBudgetPoint>>((ref) async {
  ref.watch(dbChangesProvider);
  final window = ref.watch(monthWindowProvider);
  final expenses = await ref.watch(expenseWindowProvider.future);

  final budgets = await ref
      .read(repositoryProvider)
      .monthBudgetsBetween(window.first, window.last);
  // effectiveCents 已把 cleared 归一成 null，无需额外分支
  final budgetByMonth = {
    for (final b in budgets) b.monthKey: b.effectiveCents,
  };

  return [
    for (final e in expenses)
      MonthBudgetPoint(
        monthKey: e.monthKey,
        year: e.year,
        month: e.month,
        budgetCents: budgetByMonth[e.monthKey],
        expenseCents: e.expenseCents,
      ),
  ];
});
