import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/widgets/app_shell.dart';

void main() {
  testWidgets('底部 + 号与「图标 + 文字」整体的垂直中心对齐', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppShell(location: '/home', child: const SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();

    // 「首页」这一格的图标上沿到文字下沿，就是整组元素的范围
    final iconRect = tester.getRect(find.byIcon(Icons.home_rounded));
    final labelRect = tester.getRect(find.text('首页'));
    final groupCenterY = (iconRect.top + labelRect.bottom) / 2;

    final plusCenterY = tester.getCenter(find.byIcon(Icons.add_rounded)).dy;

    expect(
      (plusCenterY - groupCenterY).abs(),
      lessThan(1),
      reason: '+ 号应居中于图标与文字的整体，而不是只对齐图标',
    );
  });
}
