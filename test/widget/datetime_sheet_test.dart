import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/sheets/datetime_sheet.dart';

void main() {
  testWidgets('日期时间弹层不提供未来时间，也没有「今天」按钮', (tester) async {
    // 默认测试画布 800x600 装不下弹层，按手机比例放大
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // 导入的备份里可能带着未来时间的记录，初值就是未来
    final future = DateTime.now().add(const Duration(days: 3));
    DateTime? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showDateTimeSheet(context, initial: future);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 右上角的「今天」点了不会让滚轮动，已经去掉
    expect(find.text('今天'), findsNothing);

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(
      picked!.isAfter(DateTime.now()),
      isFalse,
      reason: '未来初值必须被夹到此刻，否则 CupertinoDatePicker 的断言会直接崩',
    );
  });
}
