import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// 预算弹层的两种用途：改当月，或改「默认每月预算」。
enum BudgetSheetMode { currentMonth, defaultBudget }

/// 弹层只负责收集输入，落库由调用方完成（便于首页/设置页各自决定提示文案）。
class BudgetSheetResult {
  /// true 表示用户点了「清除预算」。
  final bool cleared;
  final int? amountCents;

  const BudgetSheetResult.saved(int this.amountCents) : cleared = false;
  const BudgetSheetResult.cleared()
      : cleared = true,
        amountCents = null;
}

/// P28 预算设置弹层。
///
/// [monthKey] 仅在 [BudgetSheetMode.currentMonth] 下使用；
/// [initialCents] 为当前已生效的预算，null 表示尚未设置。
Future<BudgetSheetResult?> showBudgetSheet(
  BuildContext context, {
  required BudgetSheetMode mode,
  String? monthKey,
  int? initialCents,
}) {
  return showModalBottomSheet<BudgetSheetResult>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _BudgetSheet(
      mode: mode,
      monthKey: monthKey,
      initialCents: initialCents,
    ),
  );
}

class _BudgetSheet extends StatefulWidget {
  final BudgetSheetMode mode;
  final String? monthKey;
  final int? initialCents;

  const _BudgetSheet({
    required this.mode,
    this.monthKey,
    this.initialCents,
  });

  @override
  State<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<_BudgetSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialCents == null
        ? ''
        : formatCents(widget.initialCents!).replaceAll(',', ''),
  );
  String? _error;

  bool get _isCurrentMonth => widget.mode == BudgetSheetMode.currentMonth;

  bool get _hasExisting => widget.initialCents != null;

  /// 「2026年12月」；monthKey 缺失时退回当前月。
  String get _monthLabel {
    final key = widget.monthKey ?? formatMonthKey(DateTime.now());
    return formatMonthKeyLabel(key);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _typedCents => parseAmountToCents(_controller.text);

  void _applyQuick(int cents) {
    setState(() {
      _controller.text = formatCents(cents).replaceAll(',', '');
      _error = null;
    });
  }

  void _submit() {
    final cents = _typedCents;
    if (cents == null || cents < budgetMinCents || cents > budgetMaxCents) {
      setState(() => _error = '请输入 ¥0.01 – ¥9,999,999.99 之间的金额');
      return;
    }
    Navigator.of(context).pop(BudgetSheetResult.saved(cents));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final typed = _typedCents;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                SheetHeader(
                  title: _isCurrentMonth ? '本月预算' : '默认每月预算',
                  trailing: _CloseButton(palette: palette),
                ),
                Text(
                  _isCurrentMonth ? '$_monthLabel · 只统计支出' : '用于之后未设置的月份',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
                const SizedBox(height: 12),
                _amountBox(palette),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < budgetQuickCents.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _QuickChip(
                          cents: budgetQuickCents[i],
                          selected: typed == budgetQuickCents[i],
                          palette: palette,
                          onTap: () => _applyQuick(budgetQuickCents[i]),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                _note(palette),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.error_outline_rounded,
                          size: 12, color: palette.exp),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(fontSize: 10.5, color: palette.exp),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: _submit,
                    child: const Text('保存'),
                  ),
                ),
                if (_hasExisting) ...[
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.of(context)
                        .pop(const BudgetSheetResult.cleared()),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.muted,
                      minimumSize: const Size.fromHeight(38),
                    ),
                    child: Text(
                      _isCurrentMonth ? '清除预算' : '清除默认预算',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _amountBox(AppPalette palette) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: _error == null ? palette.line : palette.exp,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isCurrentMonth ? '本月预算' : '默认每月预算',
            style: TextStyle(fontSize: 10.5, color: palette.muted),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '¥',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: false,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  onChanged: (_) {
                    if (_error != null) {
                      setState(() => _error = null);
                    } else {
                      setState(() {});
                    }
                  },
                  onSubmitted: (_) => _submit(),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.6,
                    color: palette.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: '0.00',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '0.01 – 9,999,999.99',
            style: TextStyle(fontSize: 9.5, color: palette.muted),
          ),
        ],
      ),
    );
  }

  Widget _note(AppPalette palette) {
    final text = _isCurrentMonth
        ? '只改 $_monthLabel，不影响默认每月预算，也不会沿用到其他月份；'
            '修改不影响已记录流水。'
        : '修改不会影响已生成的月份（含本月）。本月额度请在首页预算卡中修改。';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: palette.brandSoft,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 13, color: palette.brand),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.5,
                color: palette.isDark
                    ? const Color(0xFFB9C6E4)
                    : const Color(0xFF4A5B78),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final int cents;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _QuickChip({
    required this.cents,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? palette.brandSoft : palette.surface,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? AppColors.brand : palette.line,
              width: selected ? 1 : 0.5,
            ),
          ),
          child: Text(
            formatCents(cents).replaceAll('.00', ''),
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? AppColors.brand : palette.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  final AppPalette palette;

  const _CloseButton({required this.palette});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: palette.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.close_rounded, size: 14, color: palette.muted),
      ),
    );
  }
}
