import 'constants.dart';
import 'formatters.dart';

/// 预算进度状态。`unset` 表示未设置或本月已关闭。
enum BudgetStatus { unset, normal, warning, over }

/// 首页预算卡的计算结果，纯函数产出，便于单测。
class BudgetSummary {
  final int? budgetCents;
  final int usedCents;
  final int remainingCents;
  final double ratio;

  /// 使用百分比，向下取整。
  final int percent;
  final BudgetStatus status;

  const BudgetSummary({
    required this.budgetCents,
    required this.usedCents,
    required this.remainingCents,
    required this.ratio,
    required this.percent,
    required this.status,
  });

  bool get isUnset => status == BudgetStatus.unset;
  bool get isOver => status == BudgetStatus.over;

  /// 超支金额（未超支为 0）。
  int get overCents => isOver ? usedCents - (budgetCents ?? 0) : 0;

  /// 进度条宽度比例：超过 100% 时封顶为 1，避免溢出卡片。
  double get barRatio => ratio.isNaN ? 0 : ratio.clamp(0.0, 1.0);

  factory BudgetSummary.unset(int usedCents) => BudgetSummary(
        budgetCents: null,
        usedCents: usedCents,
        remainingCents: 0,
        ratio: 0,
        percent: 0,
        status: BudgetStatus.unset,
      );
}

/// 由「预算额度 + 已用金额」推导进度。
///
/// - `budgetCents` 为 null（未设置 / cleared）→ `unset`
/// - `ratio >= 0.8` 且 `<= 1.0` → `warning`
/// - `ratio > 1.0` → `over`
BudgetSummary buildBudgetSummary({int? budgetCents, required int usedCents}) {
  if (budgetCents == null || budgetCents <= 0) {
    return BudgetSummary.unset(usedCents);
  }
  final ratio = usedCents / budgetCents;
  final status = ratio > 1
      ? BudgetStatus.over
      : ratio >= budgetWarningRatio
          ? BudgetStatus.warning
          : BudgetStatus.normal;
  return BudgetSummary(
    budgetCents: budgetCents,
    usedCents: usedCents,
    remainingCents: budgetCents - usedCents,
    ratio: ratio,
    percent: (ratio * 100).floor(),
    status: status,
  );
}

/// 以 [endMonthKey] 为右端，向前取 [count] 个月（含右端），返回升序的 `yyyy-MM`。
///
/// 只用 `DateTime(year, month - n)` 做月份运算，跨年与月末由 Dart 自动处理。
/// 例：`buildMonthWindow('2026-12')` → `2026-01` ～ `2026-12`（12 个月、不跨年）；
/// `buildMonthWindow('2026-03')` → `2025-04` ～ `2026-03`（跨年）。
List<String> buildMonthWindow(String endMonthKey, {int count = trendWindowMonths}) {
  final parts = endMonthKey.split('-');
  if (parts.length != 2) return const [];
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null) return const [];

  var cursor = DateTime(year, month);
  final keys = <String>[];
  for (var i = 0; i < count; i++) {
    keys.add(formatMonthKey(cursor));
    cursor = DateTime(cursor.year, cursor.month - 1);
  }
  return keys.reversed.toList();
}
