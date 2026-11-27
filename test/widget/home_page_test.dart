import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/state/app_providers.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/pages/home_page.dart';

final _category = CategoryRecord(
  id: 'exp_food',
  name: '餐饮',
  type: 'expense',
  icon: 'restaurant',
  color: '#E24B4A',
  sortOrder: 1,
  createdAt: '2026-11-27T12:00:00.000+08:00',
  updatedAt: '2026-11-27T12:00:00.000+08:00',
);

TransactionRecord _record({int cents = 3500, String? note = '午餐'}) {
  final now = DateTime.now();
  final iso = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}T12:30:00.000+08:00';
  return TransactionRecord(
    id: 'tx-1',
    type: 'expense',
    amountCents: cents,
    categoryId: 'exp_food',
    note: note,
    occurredAt: iso,
    createdAt: iso,
    updatedAt: iso,
  );
}

Widget _app(List<Override> overrides) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const HomePage(),
      ),
    );

void main() {
  testWidgets('有数据时首页渲染金额与分类名', (tester) async {
    await tester.pumpWidget(_app([
      transactionsProvider.overrideWith((ref) async => [_record()]),
      categoriesProvider.overrideWith((ref) async => [_category]),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('−35.00'), findsOneWidget);
    // 结余卡片：收入 0 - 支出 35.00
    expect(find.text('¥-35.00'), findsOneWidget);
  });

  testWidgets('查询失败时展示错误态而不是整页灰屏', (tester) async {
    await tester.pumpWidget(_app([
      transactionsProvider
          .overrideWith((ref) async => throw StateError('db boom')),
      categoriesProvider.overrideWith((ref) async => [_category]),
    ]));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('数据加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });
}
