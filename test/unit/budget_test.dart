import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/budget.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/core/formatters.dart';

void main() {
  group('buildBudgetSummary', () {
    test('未设置或额度为 0 时走 unset', () {
      final none = buildBudgetSummary(budgetCents: null, usedCents: 1200);
      expect(none.isUnset, isTrue);
      expect(none.budgetCents, isNull);
      expect(none.remainingCents, 0);
      expect(none.percent, 0);
      expect(none.barRatio, 0);

      final zero = buildBudgetSummary(budgetCents: 0, usedCents: 1200);
      expect(zero.isUnset, isTrue);
    });

    test('正常区间：未到 80% 不告警', () {
      final summary = buildBudgetSummary(budgetCents: 300000, usedCents: 115800);
      expect(summary.status, BudgetStatus.normal);
      expect(summary.percent, 38);
      expect(summary.remainingCents, 184200);
      expect(summary.isOver, isFalse);
      expect(summary.overCents, 0);
    });

    test('恰好 80% 进入 warning', () {
      final summary = buildBudgetSummary(budgetCents: 100000, usedCents: 80000);
      expect(summary.status, BudgetStatus.warning);
      expect(summary.percent, 80);
    });

    test('恰好 100% 仍是 warning，不算超支', () {
      final summary = buildBudgetSummary(budgetCents: 100000, usedCents: 100000);
      expect(summary.status, BudgetStatus.warning);
      expect(summary.isOver, isFalse);
      expect(summary.remainingCents, 0);
      expect(summary.percent, 100);
    });

    test('超过 100% 进入 over，进度条封顶', () {
      final summary = buildBudgetSummary(budgetCents: 100000, usedCents: 130000);
      expect(summary.status, BudgetStatus.over);
      expect(summary.isOver, isTrue);
      expect(summary.overCents, 30000);
      expect(summary.remainingCents, -30000);
      expect(summary.percent, 130);
      expect(summary.barRatio, 1.0);
    });

    test('百分比向下取整，不四舍五入', () {
      // 1/3 ≈ 33.33%
      final summary = buildBudgetSummary(budgetCents: 300, usedCents: 100);
      expect(summary.percent, 33);
    });
  });

  group('buildMonthWindow', () {
    test('以 12 月为右端时是当年 1–12 月，不跨年', () {
      final window = buildMonthWindow('2026-12');
      expect(window.length, trendWindowMonths);
      expect(window.first, '2026-01');
      expect(window.last, '2026-12');
    });

    test('3 月为右端时跨到上一年 4 月', () {
      final window = buildMonthWindow('2026-03');
      expect(window.length, 12);
      expect(window.first, '2025-04');
      expect(window.last, '2026-03');
    });

    test('升序且每月只出现一次', () {
      final window = buildMonthWindow('2026-07');
      expect(window.toSet().length, window.length);
      for (var i = 1; i < window.length; i++) {
        expect(window[i].compareTo(window[i - 1]) > 0, isTrue);
      }
    });

    test('支持自定义窗口长度', () {
      final window = buildMonthWindow('2026-02', count: 3);
      expect(window, ['2025-12', '2026-01', '2026-02']);
    });

    test('非法键返回空列表', () {
      expect(buildMonthWindow('2026'), isEmpty);
      expect(buildMonthWindow('abc-def'), isEmpty);
    });
  });

  group('formatAxisMonthLabel', () {
    test('首月与 1 月带年份', () {
      expect(
        formatAxisMonthLabel('2025-04', isFirst: true, dense: true),
        '25/4',
      );
      expect(
        formatAxisMonthLabel('2026-01', isFirst: false, dense: true),
        '26/1',
      );
    });

    test('柱图只写数字，折线写「M月」', () {
      expect(
        formatAxisMonthLabel('2026-03', isFirst: false, dense: true),
        '3',
      );
      expect(
        formatAxisMonthLabel('2026-03', isFirst: false, dense: false),
        '3月',
      );
    });

    test('10 月及以后仍是两位数字，不带「月」', () {
      expect(
        formatAxisMonthLabel('2026-11', isFirst: false, dense: true),
        '11',
      );
    });
  });
}
