import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/state/app_providers.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/pages/entry_page.dart';
import 'package:tilanqiao/ui/widgets/common_widgets.dart';

CategoryRecord _category() => CategoryRecord(
      id: 'exp_food',
      name: '餐饮',
      type: 'expense',
      icon: 'restaurant',
      color: '#E24B4A',
      sortOrder: 1,
      createdAt: '2026-11-30T12:00:00.000+08:00',
      updatedAt: '2026-11-30T12:00:00.000+08:00',
    );

/// 分类直接从 provider 覆盖掉，绕开需要 sqflite 的仓库层。
Widget _app() => ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) async => [_category()]),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const EntryPage()),
    );

const _amountKey = Key('entry-amount');

TextField _amountField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_amountKey));

Finder get _noteField =>
    find.descendant(of: find.byType(NoteField), matching: find.byType(TextField));

void main() {
  // 默认 800×600 的画布装不下整个表单，备注框会落在 ListView 的
  // 可视区之外而不被构建，点不到。给一个真机尺寸。
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .views.first;
    view.physicalSize = const Size(1170, 2532);
    view.devicePixelRatio = 3;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('进页面光标就停在金额上，数字键盘在场', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.byType(Keypad), findsOneWidget);

    final amount = _amountField(tester);
    // 只读：不会建立输入法连接，所以点上去不会弹系统数字键盘
    expect(amount.readOnly, isTrue);
    // readOnly 时 showCursor 默认是 false，必须显式打开才有光标
    expect(amount.showCursor, isTrue);
    expect(amount.focusNode!.hasFocus, isTrue, reason: '光标默认在金额上');
  });

  testWidgets('点备注：光标移到备注，数字键盘收起', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    await tester.tap(_noteField);
    await tester.pump();

    expect(_amountField(tester).focusNode!.hasFocus, isFalse);
    expect(find.byType(Keypad), findsNothing, reason: '两套键盘不能同时在场');
  });

  testWidgets('从备注点回金额：数字键盘和光标都回来', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    await tester.tap(_noteField);
    await tester.pump();
    expect(find.byType(Keypad), findsNothing);

    await tester.tap(find.byKey(_amountKey));
    await tester.pump();
    // 备注失焦后会在下一帧把焦点还给金额
    await tester.pump();

    expect(find.byType(Keypad), findsOneWidget);
    expect(_amountField(tester).focusNode!.hasFocus, isTrue);
  });

  testWidgets('敲数字时只读输入框跟着更新，光标钉在末尾', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();

    final controller = _amountField(tester).controller!;
    expect(controller.text, '¥ 12');
    expect(controller.selection.baseOffset, controller.text.length);
  });
}
