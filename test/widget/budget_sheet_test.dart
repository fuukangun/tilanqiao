import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/sheets/budget_sheet.dart';

/// 打开弹层并返回结果，模拟真实调用方（首页预算卡 / 设置页条目）。
Future<BudgetSheetResult?> _open(
  WidgetTester tester, {
  required BudgetSheetMode mode,
  String? monthKey,
  int? initialCents,
}) async {
  BudgetSheetResult? result;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                result = await showBudgetSheet(
                  context,
                  mode: mode,
                  monthKey: monthKey,
                  initialCents: initialCents,
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('本月模式：标题与月份副标题取自 monthKey', (tester) async {
    await _open(
      tester,
      mode: BudgetSheetMode.currentMonth,
      monthKey: '2026-12',
      initialCents: 300000,
    );

    expect(find.text('本月预算'), findsWidgets);
    expect(find.text('2026年12月 · 只统计支出'), findsOneWidget);
    expect(find.text('3000.00'), findsOneWidget);
  });

  testWidgets('输入金额后保存返回分值', (tester) async {
    BudgetSheetResult? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showBudgetSheet(
                    context,
                    mode: BudgetSheetMode.currentMonth,
                    monthKey: '2026-12',
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '2500.5');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.cleared, isFalse);
    expect(result!.amountCents, 250050);
  });

  testWidgets('快捷金额直接填进输入框', (tester) async {
    await _open(
      tester,
      mode: BudgetSheetMode.currentMonth,
      monthKey: '2026-12',
    );

    await tester.tap(find.text('2,000'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, '2000.00');
  });

  testWidgets('超出范围不关闭弹层，给出错误提示', (tester) async {
    await _open(
      tester,
      mode: BudgetSheetMode.currentMonth,
      monthKey: '2026-12',
    );

    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    // 弹层还在，说明没 pop
    expect(find.text('保存'), findsOneWidget);
    expect(find.textContaining('请输入'), findsOneWidget);
  });

  testWidgets('未设置时不出现清除入口', (tester) async {
    await _open(
      tester,
      mode: BudgetSheetMode.currentMonth,
      monthKey: '2026-12',
    );
    expect(find.text('清除预算'), findsNothing);
  });

  testWidgets('已设置时点清除返回 cleared 结果', (tester) async {
    BudgetSheetResult? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showBudgetSheet(
                    context,
                    mode: BudgetSheetMode.currentMonth,
                    monthKey: '2026-12',
                    initialCents: 300000,
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('清除预算'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.cleared, isTrue);
    expect(result!.amountCents, isNull);
  });

  testWidgets('默认模式：文案与清除按钮都换一套', (tester) async {
    await _open(
      tester,
      mode: BudgetSheetMode.defaultBudget,
      initialCents: 300000,
    );

    expect(find.text('默认每月预算'), findsWidgets);
    expect(find.text('用于之后未设置的月份'), findsOneWidget);
    expect(find.textContaining('本月额度请在首页预算卡中修改'), findsOneWidget);
    expect(find.text('清除默认预算'), findsOneWidget);
  });
}
