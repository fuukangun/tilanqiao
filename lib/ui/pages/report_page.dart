import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../sheets/period_sheet.dart';
import '../widgets/common_widgets.dart';

/// P07 报表：月度汇总 + 年度 1–12 月支出折线 + 分类 Top5（视觉稿核心三块）。
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key});

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  int? _touchedMonth;

  Future<void> _openPeriod(ReportPeriod period) async {
    final all =
        ref.read(transactionsProvider).asData?.value ?? <TransactionRecord>[];
    final monthsWithData = {
      for (final item in all) monthKeyFromIso(item.occurredAt),
    };
    final picked = await showPeriodSheet(
      context,
      year: period.year,
      month: period.month,
      monthsWithData: monthsWithData,
      maxDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    ref.read(reportPeriodProvider.notifier).state =
        ReportPeriod(year: picked.year, month: picked.month);
    setState(() => _touchedMonth = null);
  }

  /// 是否已经到当前月：到顶后不再允许往后翻。
  bool _isAtCurrentMonth(ReportPeriod period) {
    final now = DateTime.now();
    return period.year == now.year && period.month == now.month;
  }

  void _shift(ReportPeriod period, int delta) {
    if (delta > 0 && _isAtCurrentMonth(period)) return;
    final next = period.shift(delta);
    ref.read(reportPeriodProvider.notifier).state = next;
    setState(() => _touchedMonth = null);
  }

  void _openList({int? month, String? categoryId}) {
    final period = ref.read(reportPeriodProvider);
    final target = month ?? period.month;
    ref.read(filterProvider.notifier).state = FilterState(
      categoryIds: categoryId == null ? const [] : [categoryId],
      from: DateTime(period.year, target),
      to: DateTime(period.year, target + 1, 0),
    );
    context.go('/transactions');
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final period = ref.watch(reportPeriodProvider);
    final async = ref.watch(reportProvider);
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? <CategoryRecord>[];
    final categoryMap = {for (final c in categories) c.id: c};

    final data = async.asData?.value;
    final touched = _touchedMonth ?? period.month;

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          children: [
            ScreenHead(
              title: Text(
                '报表',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                  letterSpacing: -0.3,
                ),
              ),
              trailing: GestureDetector(
                onTap: () => _openPeriod(period),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(11, 6, 8, 6),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    border: Border.all(color: palette.line, width: 0.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${period.year}',
                        style: TextStyle(
                          fontSize: 11,
                          color: const Color(0xFF66738A),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 13,
                        color: palette.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _MonthSwitcher(
              palette: palette,
              month: period.month,
              nextEnabled: !_isAtCurrentMonth(period),
              onPrev: () => _shift(period, -1),
              onNext: () => _shift(period, 1),
              onTapTitle: () => _openPeriod(period),
            ),
            const SizedBox(height: 10),
            MetricRow(
              children: [
                MetricCell(
                  label: '收入',
                  cents: data?.income ?? 0,
                  color: palette.inc,
                ),
                MetricCell(
                  label: '支出',
                  cents: data?.expense ?? 0,
                  color: palette.exp,
                ),
                MetricCell(label: '结余', cents: data?.balance ?? 0),
              ],
            ),
            SectionTitle(
              '${period.year} 消费趋势',
              trailing: '1–12月 · 支出',
            ),
            if (data == null)
              const SizedBox(
                height: 132,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              _ExpenseChart(
                palette: palette,
                monthly: data.monthlyExpense,
                selectedMonth: touched,
                tipAmountCents:
                    (data.monthlyExpense[touched - 1] * 100).round(),
                onSelect: (month) {
                  final now = DateTime.now();
                  // 未来月份不响应点选
                  if (period.year == now.year && month > now.month) return;
                  setState(() => _touchedMonth = month);
                },
                onOpenMonth: () => _openList(month: touched),
              ),
            const SizedBox(height: 6),
            const SectionTitle('分类支出 Top 5'),
            if (data != null && data.topCategories.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  '本月还没有支出记录',
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
              )
            else if (data != null)
              for (final stat in data.topCategories)
                _BarRow(
                  palette: palette,
                  name: categoryMap[stat.categoryId]?.name ?? '已删除分类',
                  color: colorByHex(
                    categoryMap[stat.categoryId]?.color ?? '#888780',
                    palette.muted,
                  ),
                  ratio: stat.ratio,
                  onTap: () => _openList(categoryId: stat.categoryId),
                ),
          ],
        ),
      ),
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  final AppPalette palette;
  final int month;
  final bool nextEnabled;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onTapTitle;

  const _MonthSwitcher({
    required this.palette,
    required this.month,
    required this.nextEnabled,
    required this.onPrev,
    required this.onNext,
    required this.onTapTitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ArrowButton(
          icon: Icons.chevron_left_rounded,
          palette: palette,
          onTap: onPrev,
        ),
        Expanded(
          child: GestureDetector(
            onTap: onTapTitle,
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: Text(
                '$month月',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
            ),
          ),
        ),
        _ArrowButton(
          icon: Icons.chevron_right_rounded,
          palette: palette,
          onTap: nextEnabled ? onNext : null,
        ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final AppPalette palette;
  final VoidCallback? onTap;

  const _ArrowButton({
    required this.icon,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.line, width: 0.5),
        ),
        child: Icon(
          icon,
          size: 15,
          color: enabled
              ? const Color(0xFF66738A)
              : palette.muted.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

class _ExpenseChart extends StatelessWidget {
  final AppPalette palette;
  final List<double> monthly;
  final int selectedMonth;
  final int tipAmountCents;
  final ValueChanged<int> onSelect;
  final VoidCallback onOpenMonth;

  const _ExpenseChart({
    required this.palette,
    required this.monthly,
    required this.selectedMonth,
    required this.tipAmountCents,
    required this.onSelect,
    required this.onOpenMonth,
  });

  static const double _leftReserved = 26;
  static const double _height = 132;

  @override
  Widget build(BuildContext context) {
    final maxValue = monthly.isEmpty ? 0.0 : monthly.reduce(math.max);
    final maxY = maxValue <= 0 ? 1000.0 : maxValue * 1.18;
    final interval = maxY / 3;

    return SizedBox(
      height: _height,
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final plotWidth = constraints.maxWidth - _leftReserved;
                return GestureDetector(
                  onTapDown: (details) {
                    if (plotWidth <= 0) return;
                    final dx = details.localPosition.dx - _leftReserved;
                    final ratio = (dx / plotWidth).clamp(0.0, 1.0);
                    onSelect((ratio * 11).round() + 1);
                  },
                  child: LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: 11,
                      minY: 0,
                      maxY: maxY,
                      clipData: const FlClipData.all(),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: interval,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: value == 0
                              ? (palette.isDark
                                  ? const Color(0xFF2B3648)
                                  : const Color(0xFFDCE2EB))
                              : (palette.isDark
                                  ? const Color(0xFF212B3A)
                                  : const Color(0xFFEDF0F5)),
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: _leftReserved,
                            interval: interval,
                            getTitlesWidget: (value, meta) {
                              if (value < 0) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Text(
                                  _shortAmount(value),
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: palette.muted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 18,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final month = value.round() + 1;
                              if (!const {1, 4, 7, 10, 12}.contains(month)) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '$month',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: palette.muted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineTouchData: const LineTouchData(enabled: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var i = 0; i < monthly.length; i++)
                              FlSpot(i.toDouble(), monthly[i]),
                          ],
                          isCurved: false,
                          color: AppColors.brand,
                          barWidth: 2.2,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: true,
                            checkToShowDot: (spot, barData) =>
                                spot.x.round() + 1 == selectedMonth,
                            getDotPainter: (spot, percent, barData, index) =>
                                FlDotCirclePainter(
                              radius: 4.5,
                              color: palette.card,
                              strokeWidth: 2.2,
                              strokeColor: AppColors.brand,
                            ),
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.brand.withValues(alpha: 0.16),
                                AppColors.brand.withValues(alpha: 0.01),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: 12,
            right: 4,
            child: GestureDetector(
              onTap: onOpenMonth,
              child: Container(
                padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: palette.line, width: 0.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF18212F).withValues(alpha: 0.07),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$selectedMonth月支出',
                      style: TextStyle(fontSize: 10, color: palette.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '¥${formatCents(tipAmountCents)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.exp,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortAmount(double value) {
    if (value <= 0) return '0';
    if (value >= 1000) {
      final k = value / 1000;
      return '${k == k.roundToDouble() ? k.toInt() : k.toStringAsFixed(1)}k';
    }
    return value.round().toString();
  }
}

class _BarRow extends StatelessWidget {
  final AppPalette palette;
  final String name;
  final Color color;
  final double ratio;
  final VoidCallback onTap;

  const _BarRow({
    required this.palette,
    required this.name,
    required this.color,
    required this.ratio,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (ratio * 100).round();

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: const Color(0xFF5F6B7C)),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Stack(
                  children: [
                    Container(
                      height: 6,
                      color: palette.isDark
                          ? const Color(0xFF232D3C)
                          : const Color(0xFFEFF2F7),
                    ),
                    FractionallySizedBox(
                      widthFactor: ratio.clamp(0.0, 1.0),
                      child: Container(height: 6, color: color),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 34,
              child: Text(
                '$percent%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11,
                  color: palette.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
