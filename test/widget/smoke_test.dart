import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/widgets/category_tile.dart';
import 'package:tilanqiao/ui/widgets/common_widgets.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

CategoryRecord _category(String id, String name) => CategoryRecord(
      id: id,
      name: name,
      type: 'expense',
      icon: 'restaurant',
      color: '#E24B4A',
      sortOrder: 1,
      createdAt: '2026-11-27T12:00:00.000+08:00',
      updatedAt: '2026-11-27T12:00:00.000+08:00',
    );

void main() {
  testWidgets('空状态展示提示与操作按钮', (tester) async {
    var tapped = false;
    await tester.pumpWidget(_wrap(EmptyState(
      message: '还没有记录',
      actionLabel: '记一笔',
      onAction: () => tapped = true,
    )));

    expect(find.text('还没有记录'), findsOneWidget);
    expect(find.text('记一笔'), findsOneWidget);

    await tester.tap(find.text('记一笔'));
    expect(tapped, isTrue);
  });

  testWidgets('空状态无操作时不显示按钮', (tester) async {
    await tester.pumpWidget(_wrap(const EmptyState(message: '没有符合条件的流水')));

    expect(find.text('没有符合条件的流水'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('分类图标缺省使用 more_horiz', (tester) async {
    await tester.pumpWidget(_wrap(const CategoryTile(category: null)));

    expect(find.byIcon(Icons.more_horiz), findsOneWidget);
  });

  testWidgets('分类网格渲染所有分类名称', (tester) async {
    final categories = [
      _category('exp_food', '餐饮'),
      _category('exp_car', '交通')
    ];
    await tester.pumpWidget(_wrap(
      CategoryGrid(
        categories: categories,
        selectedId: 'exp_food',
        onSelected: (_) {},
      ),
    ));

    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('交通'), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsNWidgets(2));
  });
}
