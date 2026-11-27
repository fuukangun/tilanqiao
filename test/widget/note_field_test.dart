import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/widgets/common_widgets.dart';

Widget _host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );

void main() {
  testWidgets('备注超过 12 个字后不再接受输入', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(NoteField(controller: controller)));

    await tester.enterText(find.byType(TextField), '和同事在楼下吃的那顿火锅真香');
    await tester.pump();

    expect(controller.text, '和同事在楼下吃的那顿火锅');
    expect(controller.text.characters.length, noteMaxLength);
  });

  testWidgets('字数提示跟着输入走，写满时显示 12/12', (tester) async {
    await tester.pumpWidget(_host(const NoteField()));

    expect(find.text('0/$noteMaxLength'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '一二三四五六七八九十十一十二');
    await tester.pump();

    expect(find.text('$noteMaxLength/$noteMaxLength'), findsOneWidget);
  });
}
