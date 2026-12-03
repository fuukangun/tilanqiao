import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/state/app_providers.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/pages/report_page.dart';

final _category = CategoryRecord(
  id: 'exp_food',
  name: '餐饮',
  type: 'expense',
  icon: 'restaurant',
  color: '#E24B4A',
  sortOrder: 1,
  createdAt: '2026-12-01T00:00:00.000+08:00',
  updatedAt: '2026-12-01T00:00:00.000+08:00',
);

/// 12 个月窗口：2026-01 ～ 2026-12。
final _window = [
  for (var m = 1; m <= 12; m++) '2026-${m.toString().padLeft(2, '0')}',
];

List<MonthExpensePoint> _expenses() => [
      for (var i = 0; i < _window.length; i++)
        MonthExpensePoint(
          monthKey: _window[i],
          year: 2026,
          month: i + 1,
          expenseCents: 100000 + i * 1000,
        ),
    ];

List<MonthBudgetPoint> _trend({bool withBudget = true}) => [
      for (var i = 0; i < _window.length; i++)
        MonthBudgetPoint(
          monthKey: _window[i],
          year: 2026,
          month: i + 1,
          // 只在 11、12 月设预算，12 月故意超支
          budgetCents: !withBudget
              ? null
              : i == 10
                  ? 120000
                  : i == 11
                      ? 100000
                      : null,
          expenseCents: 100000 + i * 1000,
        ),
    ];

Widget _app({
  required List<MonthBudgetPoint> trend,
  List<MonthExpensePoint>? expenses,
  List<TransactionRecord> transactions = const [],
}) {
  return ProviderScope(
    overrides: [
      transactionsProvider.overrideWith((ref) async => transactions),
      categoriesProvider.overrideWith((ref) async => [_category]),
      reportPeriodProvider.overrideWith((ref) => const ReportPeriod(
            year: 2026,
            month: 12,
          )),
      monthWindowProvider.overrideWithValue(_window),
      expenseWindowProvider
          .overrideWith((ref) async => expenses ?? _expenses()),
      budgetTrendProvider.overrideWith((ref) async => trend),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const ReportPage(),
    ),
  );
}

void main() {
  testWidgets('区块顺序：Top5 → 消费趋势 → 预算 vs 实际', (tester) async {
    await tester.pumpWidget(_app(trend: _trend()));
    await tester.pumpAndSettle();

    final top5 = tester.getTopLeft(find.text('2026-12 分类支出 Top5')).dy;
    final trend = tester.getTopLeft(find.text('消费趋势')).dy;
    final budget = tester.getTopLeft(find.text('预算 vs 实际')).dy;

    expect(top5 < trend, isTrue);
    expect(trend < budget, isTrue);
  });

  testWidgets('消费趋势不再带年份，改用滚动窗口说明', (tester) async {
    await tester.pumpWidget(_app(trend: _trend()));
    await tester.pumpAndSettle();

    expect(find.text('2026 消费趋势'), findsNothing);
    expect(find.text('消费趋势'), findsOneWidget);
    expect(find.text('2026-01 – 2026-12 · 支出'), findsOneWidget);
  });

  testWidgets('预算汇总行统计有预算的月份', (tester) async {
    await tester.pumpWidget(_app(trend: _trend()));
    await tester.pumpAndSettle();

    // 11 月 1200 用 1100；12 月 1000 用 1110 → 合计 2210/2200
    expect(find.textContaining('已设预算 2 个月'), findsOneWidget);
    expect(find.textContaining('合计执行 100%'), findsOneWidget);
    expect(find.textContaining('超支 1 个月'), findsOneWidget);
  });

  testWidgets('12 个月都没预算时给引导文案，图表仍在', (tester) async {
    await tester.pumpWidget(_app(trend: _trend(withBudget: false)));
    await tester.pumpAndSettle();

    expect(find.text('近 12 个月还没有设置预算'), findsOneWidget);
    expect(find.text('在首页或设置中设定后，这里会出现对比'), findsOneWidget);
    // 图表没被隐藏
    expect(find.text('预算 vs 实际'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('当月无支出时 Top5 空态文案为「当月」', (tester) async {
    await tester.pumpWidget(_app(trend: _trend()));
    await tester.pumpAndSettle();

    expect(find.text('当月还没有支出记录'), findsOneWidget);
    expect(find.text('本月还没有支出记录'), findsNothing);
  });

  testWidgets('点击折线某月，气泡跟随到该点而不是停在末尾', (tester) async {
    // 9 月（下标 8）设为 0，12 月保持最高：两点的像素高度差足够明显。
    final expenses = [
      for (var i = 0; i < _window.length; i++)
        MonthExpensePoint(
          monthKey: _window[i],
          year: 2026,
          month: i + 1,
          expenseCents: i == 8 ? 0 : 100000 + i * 1000,
        ),
    ];
    await tester.pumpWidget(_app(trend: _trend(), expenses: expenses));
    await tester.pumpAndSettle();

    final chart = tester.getRect(find.byType(LineChart));
    // 默认选中窗口最后一个月。
    expect(find.text('12月支出'), findsOneWidget);
    final defaultCenter = tester.getCenter(find.text('12月支出'));

    // 点窗口内第 9 个数据点：x 轴 0..11 线性铺满绘图区（左侧留 26）。
    const leftReserved = 26.0;
    final plotWidth = chart.width - leftReserved;
    final tapX = chart.left + leftReserved + plotWidth * 8 / 11;
    await tester.tapAt(Offset(tapX, chart.center.dy));
    await tester.pumpAndSettle();

    expect(find.text('9月支出'), findsOneWidget);
    final movedCenter = tester.getCenter(find.text('9月支出'));

    // 水平：贴在点击点附近（气泡内文本左对齐，允许几十像素偏差），
    // 而不是继续停在最右侧。
    expect((movedCenter.dx - tapX).abs(), lessThan(40));
    expect(movedCenter.dx, lessThan(defaultCenter.dx - 50));
    // 垂直：9 月金额为 0，气泡应比 12 月的高点位置更靠下。
    expect(movedCenter.dy, greaterThan(defaultCenter.dy + 20));
  });

  testWidgets('Top5 标题带年月，跟随月份切换而非折线点击', (tester) async {
    await tester.pumpWidget(_app(trend: _trend()));
    await tester.pumpAndSettle();

    expect(find.text('2026-12 分类支出 Top5'), findsOneWidget);

    // 点折线窗口内第 9 个点：气泡跟着变，Top5 标题必须保持不变。
    final chart = tester.getRect(find.byType(LineChart));
    const leftReserved = 26.0;
    final plotWidth = chart.width - leftReserved;
    await tester.tapAt(
      Offset(chart.left + leftReserved + plotWidth * 8 / 11, chart.center.dy),
    );
    await tester.pumpAndSettle();
    expect(find.text('9月支出'), findsOneWidget);
    expect(find.text('2026-12 分类支出 Top5'), findsOneWidget);

    // 切到上一月：标题跟着变。
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    expect(find.text('2026-11 分类支出 Top5'), findsOneWidget);
  });

  testWidgets('整页渲染不溢出', (tester) async {
    await tester.pumpWidget(_app(trend: _trend()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
