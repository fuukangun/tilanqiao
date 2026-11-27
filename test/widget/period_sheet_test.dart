import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/sheets/period_sheet.dart';

void main() {
  testWidgets('年份栏以当前年为最右端，且不能选未来月份', (tester) async {
    // 默认测试画布 800x600 装不下弹层，按手机比例放大
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    PeriodSelection? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showPeriodSheet(
                    context,
                    year: now.year,
                    month: now.month,
                    maxDate: now,
                  );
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

    // 最右端是当前年，不出现下一年
    expect(find.text('${now.year}'), findsOneWidget);
    expect(find.text('${now.year + 1}'), findsNothing);

    // 未来月份置灰不可选：点它不会改变选择
    if (now.month < 12) {
      final future = '${now.month + 1}月';
      expect(find.text(future), findsOneWidget);
      await tester.tap(find.text(future));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.year, now.year);
    expect(picked!.month, now.month);
  });
}
