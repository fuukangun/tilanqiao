import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/data/models.dart';

MonthBudget _budget({
  String monthKey = '2026-12',
  int amountCents = 300000,
  String source = budgetSourceManual,
}) {
  return MonthBudget(
    monthKey: monthKey,
    amountCents: amountCents,
    source: source,
    createdAt: '2026-12-01T09:00:00.000+08:00',
    updatedAt: '2026-12-01T09:00:00.000+08:00',
  );
}

void main() {
  group('MonthBudget', () {
    test('手动额度生效', () {
      final record = _budget();
      expect(record.isCleared, isFalse);
      expect(record.effectiveCents, 300000);
      expect(record.year, 2026);
      expect(record.month, 12);
    });

    test('cleared 记录没有生效额度，即使金额为 0', () {
      final record = _budget(amountCents: 0, source: budgetSourceCleared);
      expect(record.isCleared, isTrue);
      expect(record.effectiveCents, isNull);
    });

    test('脏数据（金额 <= 0 且非 cleared）也按未设置处理', () {
      expect(_budget(amountCents: 0).effectiveCents, isNull);
      expect(_budget(amountCents: -100).effectiveCents, isNull);
    });

    test('fromRow 容忍 camelCase 金额，缺 source 时按手动处理', () {
      final snake = MonthBudget.fromRow({
        'month_key': '2026-03',
        'amount_cents': 150000,
        'source': budgetSourceDefault,
        'created_at': '2026-03-01T00:00:00.000+08:00',
        'updated_at': '2026-03-01T00:00:00.000+08:00',
      });
      expect(snake.monthKey, '2026-03');
      expect(snake.effectiveCents, 150000);
      expect(snake.source, budgetSourceDefault);

      // 备份还原走的是另一套键名，这里只保证金额不丢。
      final camel = MonthBudget.fromRow({
        'month_key': '2026-04',
        'amountCents': 80000,
      });
      expect(camel.monthKey, '2026-04');
      expect(camel.effectiveCents, 80000);
      expect(camel.source, budgetSourceManual);
    });
  });

  group('MonthBudgetPoint', () {
    MonthBudgetPoint point({int? budgetCents, required int expenseCents}) {
      return MonthBudgetPoint(
        monthKey: '2026-12',
        year: 2026,
        month: 12,
        budgetCents: budgetCents,
        expenseCents: expenseCents,
      );
    }

    test('无预算不画底柱', () {
      final p = point(budgetCents: null, expenseCents: 50000);
      expect(p.hasBudget, isFalse);
      expect(p.percent, 0);
      expect(p.isOver, isFalse);
      expect(p.overCents, 0);
    });

    test('预算为 0 等同于无预算', () {
      expect(point(budgetCents: 0, expenseCents: 100).hasBudget, isFalse);
    });

    test('执行率向下取整', () {
      expect(point(budgetCents: 300, expenseCents: 100).percent, 33);
      expect(point(budgetCents: 300000, expenseCents: 115800).percent, 38);
    });

    test('超支金额按差值算', () {
      final p = point(budgetCents: 100000, expenseCents: 130000);
      expect(p.isOver, isTrue);
      expect(p.overCents, 30000);
    });

    test('恰好用完不算超支', () {
      final p = point(budgetCents: 100000, expenseCents: 100000);
      expect(p.isOver, isFalse);
      expect(p.overCents, 0);
      expect(p.percent, 100);
    });
  });
}
