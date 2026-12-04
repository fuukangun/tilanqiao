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

/// P35 App 内 · 小组件预览页。
///
/// 桌面上没法做动效（RemoteViews 限制），所以把「猫随预算变化」这件事放到
/// App 内演示：拖滑块就能看到 0% 到 120% 的每一帧，不用真的加一个小组件。
class WidgetPreviewPage extends ConsumerStatefulWidget {
  const WidgetPreviewPage({super.key});

  @override
  ConsumerState<WidgetPreviewPage> createState() => _WidgetPreviewPageState();
}

class _WidgetPreviewPageState extends ConsumerState<WidgetPreviewPage> {
  /// 演示用的固定预算：¥3,000。金额随滑块变化，但预算保持不变——
  /// 否则「消耗比例」这个变量就不成立了。
  static const int _demoBudgetCents = 300000;

  double _ratio = 0.39;
  bool _wide = true;
  bool _dark = false;
  bool _unset = false;

  /// 预览用的「隐藏金额」开关。初值跟随真实设置（`widgetShowAmountProvider` 取反）——
  /// 用户已经设成隐藏却看到一个露金额的预览，会以为设置没生效。
  late bool _hideAmount;

  @override
  void initState() {
    super.initState();
    _hideAmount = !ref.read(widgetShowAmountProvider);
  }

  WidgetSnapshot get _snapshot {
    // 未设置态直接走生产路径（budget=null → PetStage.unset），
    // 这样预览里的「未设置 / 点我设置 / 设个月度预算」与桌面同源，不会各写一套文案。
    return buildWidgetSnapshot(
      monthKey: formatMonthKey(DateTime.now()),
      budget: _unset
          ? null
          : MonthBudget(
              monthKey: formatMonthKey(DateTime.now()),
              amountCents: _demoBudgetCents,
              source: budgetSourceManual,
              createdAt: '',
              updatedAt: '',
            ),
      expenseCents: _unset ? 0 : (_demoBudgetCents * _ratio).round(),
      amountHidden: _hideAmount,
    );
  }

  Future<void> _addToHome() async {
    final ok = await const WidgetBridge().requestPin();
    if (!mounted) return;
    if (!ok) {
      showAppSnack(context, '当前桌面不支持直接添加，请按步骤手动添加');
      return;
    }
    // 系统会弹确认框，用户点了「添加」才算成功；这里没有回调，
    // 只刷新实例数，回到设置页时状态就是新的。
    ref.invalidate(widgetInstanceCountProvider);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final snapshot = _snapshot;
    final percent = (_ratio * 100).round();

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            ScreenHead(
              title: Text(
                '橘座粮仓',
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
            ),
            const SizedBox(height: 6),

            // 预览台：深色预览时连「桌面」也一起变深，否则卡片浮在亮底上看不出效果
            Container(
              padding: const EdgeInsets.symmetric(vertical: 22),
              decoration: BoxDecoration(
                color: _dark ? const Color(0xFF0E1218) : palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: palette.line, width: 0.5),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ScaledPetWidgetCard(
                    snapshot: snapshot,
                    wide: _wide,
                    dark: _dark,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 尺寸 / 深浅 / 未设置态
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Chip(
                  label: '2×2',
                  selected: !_wide,
                  palette: palette,
                  onTap: () => setState(() => _wide = false),
                ),
                _Chip(
                  label: '4×2',
                  selected: _wide,
                  palette: palette,
                  onTap: () => setState(() => _wide = true),
                ),
                _Chip(
                  label: '深色',
                  selected: _dark,
                  palette: palette,
                  onTap: () => setState(() => _dark = !_dark),
                ),
                _Chip(
                  label: '未设置预算',
                  selected: _unset,
                  palette: palette,
                  onTap: () => setState(() => _unset = !_unset),
                ),
                _Chip(
                  label: '隐藏金额',
                  selected: _hideAmount,
                  palette: palette,
                  onTap: () => setState(() => _hideAmount = !_hideAmount),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 滑块
            Row(
              children: [
                Text(
                  '本月已用',
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
                const Spacer(),
                Text(
                  _unset ? '—' : '$percent%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.brand,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Slider(
              value: _ratio,
              min: 0,
              max: 1.2,
              divisions: 120,
              activeColor: palette.brand,
              onChanged: _unset
                  ? null
                  : (value) => setState(() => _ratio = value),
            ),
            Row(
              children: [
                Text('0%', style: TextStyle(fontSize: 10, color: palette.muted)),
                const Spacer(),
                Text('100%',
                    style: TextStyle(fontSize: 10, color: palette.muted)),
                const Spacer(),
                Text('120%',
                    style: TextStyle(fontSize: 10, color: palette.muted)),
              ],
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '这是你桌面上的样子。预算当口粮：花得越多，橘座越胖、口粮越少；'
                '超支它就撑爆。桌面上的配色跟随系统深浅色，这里只是预览。'
                '隐藏金额时数字变成 ¥•••，百分比与体重照常显示——体型本身也会说话。',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.6,
                  color: palette.muted,
                ),
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: _addToHome,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.brand,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                ),
                child: const Text(
                  '添加到桌面',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () => context.push('/widget/guide'),
                style: TextButton.styleFrom(
                  foregroundColor: palette.muted,
                  textStyle: const TextStyle(fontSize: 12),
                ),
                child: const Text('手动添加步骤 ›'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.brandSoft : palette.card,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          border: Border.all(
            color: selected ? palette.brand : palette.line,
            width: selected ? 1 : 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.brand : palette.ink,
          ),
        ),
      ),
    );
  }
}
