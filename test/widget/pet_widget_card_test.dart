import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/core/formatters.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/data/widget_snapshot.dart';
import 'package:tilanqiao/ui/widgets/pet_widget_card.dart';

/// 预览卡片是桌面布局的 App 内复刻，**溢出必须在这里暴露**——
/// 桌面上溢出是静默截断，用户只看到半个数字；测试里溢出会直接失败。
void main() {
  final monthKey = formatMonthKey(DateTime(2026, 12, 4));

  WidgetSnapshot snap({
    required double ratio,
    bool unset = false,
    bool hideAmount = false,
  }) {
    return buildWidgetSnapshot(
      monthKey: monthKey,
      budget: unset
          ? null
          : MonthBudget(
              monthKey: monthKey,
              amountCents: 300000,
              source: budgetSourceManual,
              createdAt: '',
              updatedAt: '',
            ),
      expenseCents: unset ? 0 : (300000 * ratio).round(),
      amountHidden: hideAmount,
      now: DateTime(2026, 12, 4),
    );
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    required WidgetSnapshot snapshot,
    required bool wide,
    bool dark = false,
    double width = 360,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: ScaledPetWidgetCard(
                snapshot: snapshot,
                wide: wide,
                dark: dark,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('4×2 各档位都不溢出，且显示体重与百分比', (tester) async {
    for (final ratio in [0.0, 0.12, 0.25, 0.5, 0.75, 0.9, 1.0, 1.2]) {
      final snapshot = snap(ratio: ratio);
      await pumpCard(tester, snapshot: snapshot, wide: true);

      expect(
        find.text(snapshot.weightText),
        findsOneWidget,
        reason: 'ratio=$ratio 应显示体重 ${snapshot.weightText}',
      );
      expect(
        find.text('已用 ${snapshot.percentText}'),
        findsOneWidget,
        reason: 'ratio=$ratio 应显示已用百分比',
      );
      expect(tester.takeException(), isNull, reason: 'ratio=$ratio 出现异常');
    }
  });

  testWidgets('2×2 各档位都不溢出，金额行带前缀', (tester) async {
    for (final ratio in [0.0, 0.25, 0.5, 0.75, 0.9, 1.0, 1.2]) {
      final snapshot = snap(ratio: ratio);
      await pumpCard(tester, snapshot: snapshot, wide: false);

      expect(
        find.text(snapshot.compactAmount),
        findsOneWidget,
        reason: 'ratio=$ratio 应显示金额 ${snapshot.compactAmount}',
      );
      if (snapshot.compactTag.isNotEmpty) {
        expect(find.text(snapshot.compactTag), findsOneWidget);
      }
      expect(tester.takeException(), isNull, reason: 'ratio=$ratio 出现异常');
    }
  });

  testWidgets('未设置态显示引导语，不显示体重', (tester) async {
    final snapshot = snap(ratio: 0, unset: true);
    await pumpCard(tester, snapshot: snapshot, wide: false);

    expect(find.text('未设置'), findsOneWidget);
    expect(find.text('点我设置'), findsOneWidget);
    expect(find.textContaining('kg'), findsNothing);
  });

  testWidgets('隐藏金额：2×2 变 ¥••• 且金额旁只有一枚锁', (tester) async {
    final snapshot = snap(ratio: 0.4, hideAmount: true);
    await pumpCard(tester, snapshot: snapshot, wide: false);

    expect(find.text('¥•••'), findsOneWidget);
    // 锁跟着金额走，语义是「这个数字被藏了」；有且只有一枚。
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    // 猫的图不再随金额开关变——体型是主线信息，不能被一张蒙眼猫抹平。
    expect(find.image(AssetImage('assets/pet/pet_stage_2.png')), findsOneWidget);
  });

  testWidgets('隐藏金额：4×2 副文案也不泄露金额', (tester) async {
    final snapshot = snap(ratio: 0.4, hideAmount: true);
    await pumpCard(tester, snapshot: snapshot, wide: true);

    expect(snapshot.secondaryText, '还剩 ¥•••');
    expect(find.text('还剩 ¥•••'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    // 真实金额一个字符都不该出现在卡片上
    expect(find.textContaining('1,800'), findsNothing);
  });

  testWidgets('未设置态即使开了隐藏金额也不显示锁', (tester) async {
    final snapshot = snap(ratio: 0, unset: true, hideAmount: true);
    await pumpCard(tester, snapshot: snapshot, wide: false);

    // 没有金额可藏，锁就没有意义
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    expect(find.text('点我设置'), findsOneWidget);
  });

  testWidgets('深色与窄屏（110dp）下同样不溢出', (tester) async {
    final snapshot = snap(ratio: 1.2);
    await pumpCard(
      tester,
      snapshot: snapshot,
      wide: false,
      dark: true,
      width: 110,
    );
    expect(tester.takeException(), isNull);
  });
}
