import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class PeriodSelection {
  final int year;
  final int month;

  const PeriodSelection(this.year, this.month);
}

/// P08 月份年份选择器：年份行 + 月份网格，有数据的月份带圆点。
///
/// [maxDate] 用于限制可选上限（报表传入「今天」，避免翻到未来月份）。
/// 年份行固定以 [maxDate] 所在年份（默认当前年）为最右端。
Future<PeriodSelection?> showPeriodSheet(
  BuildContext context, {
  required int year,
  required int month,
  Set<String> monthsWithData = const {},
  DateTime? maxDate,
}) {
  return showModalBottomSheet<PeriodSelection>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _PeriodSheet(
      initialYear: year,
      initialMonth: month,
      monthsWithData: monthsWithData,
      maxDate: maxDate,
    ),
  );
}

class _PeriodSheet extends StatefulWidget {
  final int initialYear;
  final int initialMonth;
  final Set<String> monthsWithData;
  final DateTime? maxDate;

  const _PeriodSheet({
    required this.initialYear,
    required this.initialMonth,
    required this.monthsWithData,
    this.maxDate,
  });

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late int _year = widget.initialYear;
  late int _month = widget.initialMonth;

  int get _maxYear => widget.maxDate?.year ?? DateTime.now().year;

  /// 上限月份：选中上限年时取上限月份，否则 12 月。
  int get _maxMonth =>
      _year == _maxYear ? (widget.maxDate?.month ?? DateTime.now().month) : 12;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final maxYear = _maxYear;
    // 最右端固定为上限年份；若已选年份更早，则向左扩展窗口。
    final startYear = _year < maxYear - 3 ? _year : maxYear - 3;
    final years = [for (var y = startYear; y <= maxYear; y++) y];

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            const SheetHeader(title: '选择年月'),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 7.0;
                final cellWidth = years.length <= 4
                    ? (constraints.maxWidth - gap * (years.length - 1)) /
                        years.length
                    : 72.0;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.zero,
                  child: Row(
                    children: [
                      for (var i = 0; i < years.length; i++) ...[
                        if (i > 0) const SizedBox(width: gap),
                        SizedBox(
                          width: cellWidth,
                          child: _YearCell(
                            year: years[i],
                            selected: years[i] == _year,
                            palette: palette,
                            onTap: () => setState(() {
                              _year = years[i];
                              if (_month > _maxMonth) _month = _maxMonth;
                            }),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.55,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final month = index + 1;
                final enabled = _year < _maxYear || month <= _maxMonth;
                final selected = month == _month;
                final hasData = widget.monthsWithData
                    .contains('$_year-${month.toString().padLeft(2, '0')}');
                return GestureDetector(
                  onTap: enabled ? () => setState(() => _month = month) : null,
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected ? palette.brandSoft : palette.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: selected ? AppColors.brand : Colors.transparent,
                        width: 0.5,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          '$month月',
                          style: TextStyle(
                            fontSize: 12,
                            color: !enabled
                                ? palette.muted.withValues(alpha: 0.45)
                                : (selected ? AppColors.brand : palette.ink),
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                        if (hasData)
                          Positioned(
                            bottom: 8,
                            child: Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color:
                                    selected ? AppColors.brand : palette.muted,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context)
                        .pop(PeriodSelection(_year, _month)),
                    child: const Text('确定'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _YearCell extends StatelessWidget {
  final int year;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _YearCell({
    required this.year,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.brand : palette.surface,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          '$year',
          style: TextStyle(
            fontSize: 11.5,
            color: selected ? Colors.white : palette.muted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
