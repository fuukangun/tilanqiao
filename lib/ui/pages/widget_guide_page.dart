import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../data/widget_bridge.dart';
import '../../data/widget_snapshot.dart';
import '../../state/widget_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/common_widgets.dart';
import '../widgets/pet_widget_card.dart';

/// P36 App 内 · 添加引导页。
///
/// 「直接添加」走系统 `requestPinAppWidget`（API 26+）。很多国产桌面不支持这个 API，
/// 所以**必须有手动步骤**兜底，并且按钮失败时给明确提示，而不是静默无反应。
class WidgetGuidePage extends ConsumerStatefulWidget {
  const WidgetGuidePage({super.key});

  @override
  ConsumerState<WidgetGuidePage> createState() => _WidgetGuidePageState();
}

class _WidgetGuidePageState extends ConsumerState<WidgetGuidePage> {
  static const _steps = [
    ('长按桌面空白处', '直到桌面进入编辑状态，底部出现「小组件」入口'),
    ('选择「小组件」', '在列表里找到「提篮桥」'),
    ('把「橘座 · 本月口粮」拖到桌面', '默认 2×2，向右拉宽会变成 4×2'),
  ];

  bool _requesting = false;

  Future<void> _addToHome() async {
    if (_requesting) return;
    setState(() => _requesting = true);
    final ok = await const WidgetBridge().requestPin();
    if (!mounted) return;
    setState(() => _requesting = false);
    if (!ok) {
      showAppSnack(context, '当前桌面不支持直接添加，请按上方步骤手动添加');
      return;
    }
    ref.invalidate(widgetInstanceCountProvider);
    showAppSnack(context, '已发起添加，请在系统弹窗里确认');
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final count = ref.watch(widgetInstanceCountProvider).asData?.value ?? 0;

    // 引导页里的预览用固定演示数据：这一页讲的是「长什么样」，
    // 不是「你现在多少」，真实数字在预览页拖动滑块看。
    // 金额是否隐藏跟随真实设置——否则用户设了隐藏，进引导页却看见一个露金额的卡片，
    // 会以为设置没生效。
    final monthKey = formatMonthKey(DateTime.now());
    final demo = buildWidgetSnapshot(
      monthKey: monthKey,
      budget: MonthBudget(
        monthKey: monthKey,
        amountCents: 300000,
        source: budgetSourceManual,
        createdAt: '',
        updatedAt: '',
      ),
      expenseCents: 115800,
      amountHidden: !ref.watch(widgetShowAmountProvider),
    );

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            ScreenHead(
              title: Text(
                '桌面小组件',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                  letterSpacing: -0.3,
                ),
              ),
              leading: SquareIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                semanticLabel: '返回',
                onTap: () => context.pop(),
              ),
              trailing: Text(
                count > 0 ? '已添加 $count 个' : '未添加',
                style: TextStyle(
                  fontSize: 11,
                  color: count > 0 ? palette.brand : palette.muted,
                  fontWeight: count > 0 ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(height: 6),

            Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ScaledPetWidgetCard(snapshot: demo),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                '用一只橘猫记住本月预算',
                style: TextStyle(fontSize: 11.5, color: palette.muted),
              ),
            ),
            const SizedBox(height: 20),

            Text(
              '手动添加',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: palette.muted,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _steps.length; i++)
              _StepRow(
                index: i + 1,
                title: _steps[i].$1,
                subtitle: _steps[i].$2,
                palette: palette,
                isLast: i == _steps.length - 1,
              ),
            const SizedBox(height: 22),

            SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: _requesting ? null : _addToHome,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.brand,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                ),
                child: const Text(
                  '直接添加',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '部分桌面不支持直接添加，会提示你按上方步骤操作',
                style: TextStyle(fontSize: 10.5, color: palette.muted),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: () => context.push('/widget/preview'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.ink,
                  side: BorderSide(color: palette.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                ),
                child: const Text(
                  '预览效果',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final int index;
  final String title;
  final String subtitle;
  final AppPalette palette;
  final bool isLast;

  const _StepRow({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$index',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.brand,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: palette.line,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
