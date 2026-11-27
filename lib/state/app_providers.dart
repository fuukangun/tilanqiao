import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
final dbChangesProvider = ChangeNotifierProvider<DbChangeNotifier>(
    (ref) => AppDatabase.instance.changes);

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
  final List<double> monthlyExpense;
  final List<CategoryStat> topCategories;

  const ReportData({
    required this.year,
    required this.month,
    required this.income,
    required this.expense,
    required this.balance,
    required this.prevExpense,
    required this.monthlyExpense,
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

  final monthlyExpense = List<double>.filled(12, 0);
  var yearExpense = 0;
  for (final item in transactions) {
    final date = parseIso(item.occurredAt).toLocal();
    if (date.year != period.year || !item.isExpense) continue;
    monthlyExpense[date.month - 1] += item.amountCents / 100;
    yearExpense += item.amountCents;
  }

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
    if (date.year != prev.year || date.month != prev.month || !item.isExpense)
      continue;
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

  // 保持 yearExpense 被使用，避免分析器告警；同时供未来年度汇总扩展。
  assert(yearExpense >= 0);

  return ReportData(
    year: period.year,
    month: period.month,
    income: income,
    expense: expense,
    balance: income - expense,
    prevExpense: prevExpense,
    monthlyExpense: monthlyExpense,
    topCategories: top,
  );
});
