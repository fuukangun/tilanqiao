import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/data/app_repository.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/state/app_providers.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/sheets/filter_sheet.dart';

/// 只覆写查询方法，避免测试触达真实数据库。
class _FakeRepository extends AppRepository {
  @override
  Future<List<TransactionRecord>> transactions({
    String? type,
    List<String>? categoryIds,
    String? fromIso,
    String? toIso,
    String? keyword,
  }) async =>
      const [];
}

CategoryRecord _category(String id, String name, String type) => CategoryRecord(
      id: id,
      name: name,
      type: type,
      icon: 'dots',
      color: '#888780',
      sortOrder: 1,
      createdAt: '2026-11-01T00:00:00.000+08:00',
      updatedAt: '2026-11-01T00:00:00.000+08:00',
    );

void main() {
  testWidgets('筛选面板的分类随类型联动', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(_FakeRepository()),
          categoriesProvider.overrideWith((ref) async => [
                _category('exp_food', '餐饮', typeExpense),
                _category('exp_car', '交通', typeExpense),
                _category('inc_salary', '工资', typeIncome),
                _category('inc_bonus', '奖金', typeIncome),
              ]),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showFilterSheet(
                    context,
                    initial: const FilterState(),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 默认「全部」：支出与收入分类都可见
    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('工资'), findsOneWidget);

    // 选「支出」后只剩支出分类
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('工资'), findsNothing);
    expect(find.text('奖金'), findsNothing);

    // 切到「收入」只剩收入分类
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(find.text('餐饮'), findsNothing);
    expect(find.text('工资'), findsOneWidget);

    // 有取消与确认按钮
    expect(find.text('取消'), findsOneWidget);
    expect(find.textContaining('查看'), findsOneWidget);
  });
}
