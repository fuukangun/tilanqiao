import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/app_repository.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/state/app_providers.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/pages/categories_page.dart';

CategoryRecord _category() => CategoryRecord(
      id: 'exp_food',
      name: '餐饮',
      type: 'expense',
      icon: 'restaurant',
      color: '#E24B4A',
      sortOrder: 1,
      createdAt: '2026-12-02T12:00:00.000+08:00',
      updatedAt: '2026-12-02T12:00:00.000+08:00',
    );

class _FakeRepository extends AppRepository {
  bool deleted = false;

  @override
  Future<bool> deleteCategory(String id) async {
    deleted = true;
    return true;
  }
}

Widget _app(Map<String, int> usage, _FakeRepository repository) =>
    ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) async => [_category()]),
        categoryUsageProvider.overrideWith((ref) async => usage),
        repositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const CategoriesPage(),
      ),
    );

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1170, 2532);
    view.devicePixelRatio = 3;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('分类下有流水时不能删除，也不调用删除接口', (tester) async {
    final repository = _FakeRepository();
    await tester.pumpWidget(_app({'exp_food': 3}, repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('餐饮'));
    await tester.pumpAndSettle();
    expect(find.text('编辑分类'), findsOneWidget);
    expect(find.text('该分类下有 3 条流水，不能删除'), findsOneWidget);

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('无法删除'), findsOneWidget);
    expect(find.textContaining('还有 3 条流水'), findsOneWidget);

    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(find.text('编辑分类'), findsOneWidget);
    expect(repository.deleted, isFalse);
  });

  testWidgets('分类下没有流水时删除正常执行', (tester) async {
    final repository = _FakeRepository();
    await tester.pumpWidget(_app({'exp_food': 0}, repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('餐饮'));
    await tester.pumpAndSettle();
    expect(find.text('该分类下有 0 条流水，不能删除'), findsNothing);

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('删除这个分类？'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '删除'));
    await tester.pumpAndSettle();

    expect(repository.deleted, isTrue);
    expect(find.text('已删除分类「餐饮」'), findsOneWidget);
  });
}
