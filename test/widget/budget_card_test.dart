import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/widgets/budget_card.dart';

MonthBudget _record({
  int amountCents = 300000,
  String source = budgetSourceManual,
}) {
  return MonthBudget(
    monthKey: '2026-12',
    amountCents: amountCents,
    source: source,
    createdAt: '2026-12-01T00:00:00.000+08:00',
    updatedAt: '2026-12-01T00:00:00.000+08:00',
  );
}

Widget _app({
  required MonthBudget? record,
  bool loading = false,
  int expenseCents = 0,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: BudgetCard(
          record: record,
          loading: loading,
          expenseCents: expenseCents,
          onTap: () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('无记录时是虚线引导卡', (tester) async {
    await tester.pumpWidget(_app(record: null));
    expect(find.text('设置本月预算'), findsOneWidget);
    expect(find.text('给这个月定个花钱上限'), findsOneWidget);
  });

  testWidgets('加载中先出骨架，不闪「未设置」', (tester) async {
    await tester.pumpWidget(_app(record: null, loading: true));
    expect(find.text('设置本月预算'), findsNothing);
  });

  testWidgets('cleared 记录显示已关闭并可点击恢复', (tester) async {
    await tester.pumpWidget(
      _app(record: _record(amountCents: 0, source: budgetSourceCleared)),
    );
    expect(find.text('本月未设预算'), findsOneWidget);
    expect(find.text('本月已关闭预算，点击恢复'), findsOneWidget);
  });

  testWidgets('正常态展示预算、剩余、已用与百分比', (tester) async {
    await tester.pumpWidget(_app(record: _record(), expenseCents: 115800));
    expect(find.text('12月预算'), findsOneWidget);
    expect(find.text('¥3,000.00'), findsOneWidget);
    expect(find.text('剩余 ¥1,842.00'), findsOneWidget);
    expect(find.text('已用 ¥1,158.00'), findsOneWidget);
    expect(find.text('38%'), findsOneWidget);
    expect(find.text('本月已超出预算'), findsNothing);
  });

  testWidgets('超支态改文案为「超支」并给出状态说明', (tester) async {
    await tester.pumpWidget(_app(record: _record(), expenseCents: 330000));
    expect(find.text('超支 ¥300.00'), findsOneWidget);
    expect(find.text('本月已超出预算'), findsOneWidget);
    expect(find.text('110%'), findsOneWidget);
  });

  testWidgets('进度条封顶 100%，不溢出卡片', (tester) async {
    await tester.pumpWidget(_app(record: _record(), expenseCents: 900000));
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 1.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('流水还没加载完时金额位显示占位', (tester) async {
    await tester.pumpWidget(
      _app(record: _record(), loading: true, expenseCents: 0),
    );
    expect(find.text('已用 —'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
  });
}
