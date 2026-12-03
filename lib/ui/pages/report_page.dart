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

/// P07 / P32 报表：三指标 → yyyy-MM 分类支出 Top5 → 消费趋势 → 预算 vs 实际。
///
/// 两张图共用 [monthWindowProvider] 与 [expenseWindowProvider]，时间轴只有一个
/// 来源：改选中月，两图同步平移；同一个月在两图里的数值不可能不同。
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key});

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  /// 折线选中下标（0..11，窗口内位置）。
  int? _trendLineIndex;

  /// 柱图选中下标；null 时汇总行占据提示卡槽位。
  int? _trendBarIndex;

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
    _resetSelection();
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
    _resetSelection();
  }

  void _resetSelection() {
    if (_trendLineIndex == null && _trendBarIndex == null) return;
    setState(() {
      _trendLineIndex = null;
      _trendBarIndex = null;
    });
  }

  /// 当月分类 Top5 跳明细：筛的是选中月，`period.year` 是对的。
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

  /// 按窗口内某个月跳明细。**年份必须取自键本身**——滚动窗口跨年时
  /// 用 `period.year` 会筛错年份。消费趋势与预算趋势共用这一个入口。
  void _openWindowMonth(String monthKey) {
    final year = int.parse(monthKey.substring(0, 4));
    final month = int.parse(monthKey.substring(5, 7));
    ref.read(filterProvider.notifier).state = FilterState(
      categoryIds: const [],
      from: DateTime(year, month),
      to: DateTime(year, month + 1, 0),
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

    final window = ref.watch(monthWindowProvider);
    final windowAsync = ref.watch(expenseWindowProvider);
    final trendAsync = ref.watch(budgetTrendProvider);
    final expensePoints =
        windowAsync.valueOrNull ?? const <MonthExpensePoint>[];
    final trendPoints = trendAsync.valueOrNull ?? const <MonthBudgetPoint>[];

    final data = async.asData?.value;
    final now = DateTime.now();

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

            // ---- 分类支出 Top5（跟随上方月份切换，不随折线点击变化）----
            SectionTitle(
              '${formatMonthKey(DateTime(period.year, period.month))} 分类支出 Top5',
            ),
            if (data != null && data.topCategories.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  '当月还没有支出记录',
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

            // ---- 消费趋势（滚动 12 个月）----
            SectionTitle(
              '消费趋势',
              trailing: '${window.first} – ${window.last} · 支出',
            ),
            if (windowAsync.isLoading)
              const SizedBox(
                height: 132,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              _ExpenseChart(
                palette: palette,
                points: expensePoints,
                selectedIndex:
                    _trendLineIndex ?? math.max(expensePoints.length - 1, 0),
                onSelect: (index) => setState(() => _trendLineIndex = index),
                onOpenMonth: () {
                  if (expensePoints.isEmpty) return;
                  final index = _trendLineIndex ?? expensePoints.length - 1;
                  _openWindowMonth(expensePoints[index].monthKey);
                },
              ),

            // ---- 预算 vs 实际 ----
            const SectionTitle('预算 vs 实际', trailing: '预算 / 实际'),
            if (trendAsync.isLoading)
              const SizedBox(
                height: 196,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (trendAsync.hasError)
              _TrendError(
                palette: palette,
                onRetry: () => ref.invalidate(budgetTrendProvider),
              )
            else ...[
              // 汇总行与提示卡共用同一槽位、等高切换，避免浮层压住柱体。
              if (_trendBarIndex == null)
                _TrendSummaryRow(palette: palette, points: trendPoints)
              else
                _TrendTipRow(
                  palette: palette,
                  point: trendPoints[_trendBarIndex!],
                  isCurrentMonth:
                      trendPoints[_trendBarIndex!].year == now.year &&
                          trendPoints[_trendBarIndex!].month == now.month,
                  onTap: () =>
                      _openWindowMonth(trendPoints[_trendBarIndex!].monthKey),
                ),
              const SizedBox(height: 6),
              _BudgetTrendChart(
                palette: palette,
                points: trendPoints,
                selectedIndex: _trendBarIndex,
                onSelect: (index) => setState(() {
                  _trendBarIndex = _trendBarIndex == index ? null : index;
                }),
              ),
            ],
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

// ---------------------------------------------------------------------------
// 消费趋势（折线）
// ---------------------------------------------------------------------------

class _ExpenseChart extends StatelessWidget {
  final AppPalette palette;
  final List<MonthExpensePoint> points;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onOpenMonth;

  const _ExpenseChart({
    required this.palette,
    required this.points,
    required this.selectedIndex,
    required this.onSelect,
    required this.onOpenMonth,
  });

  static const double _leftReserved = 26;
  static const double _bottomReserved = 18;
  static const double _height = 132;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox(height: _height);

    final values = [for (final p in points) p.expenseCents / 100];
    final maxValue = values.reduce(math.max);
    final maxY = maxValue <= 0 ? 1000.0 : maxValue * 1.18;
    final interval = maxY / 3;
    final safeIndex = selectedIndex.clamp(0, points.length - 1);
    final selected = points[safeIndex];

    // 气泡宽度随金额位数变化，写死宽度会在 ¥12,345.67 这类金额上溢出，
    // 所以先用 TextPainter 实测两行文本，再按实测尺寸定位。
    final scaler = MediaQuery.textScalerOf(context);
    final titleStyle = TextStyle(fontSize: 10, color: palette.muted);
    final valueStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: palette.exp,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final titleText = '${selected.month}月支出';
    final valueText = '¥${formatCents(selected.expenseCents)}';

    Size measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      return Size(painter.width, painter.height);
    }

    final titleSize = measure(titleText, titleStyle);
    final valueSize = measure(valueText, valueStyle);
    // 左右内边距 9+9，上下 6+6，两行之间 2。
    final bubbleWidth = math.max(titleSize.width, valueSize.width) + 18;
    final bubbleHeight = titleSize.height + 2 + valueSize.height + 12;

    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final plotWidth = constraints.maxWidth - _leftReserved;
          final plotHeight = _height - _bottomReserved;

          // 与 fl_chart 的映射保持一致：x 线性铺满绘图区，y 从底部往上。
          final ratio =
              points.length <= 1 ? 0.0 : safeIndex / (points.length - 1);
          final pointX = _leftReserved + plotWidth * ratio;
          final pointY = plotHeight * (1 - values[safeIndex] / maxY);

          // 默认贴在点的正上方；顶部放不下时翻到点下方，避免被裁掉。
          var bubbleTop = pointY - bubbleHeight - 10;
          if (bubbleTop < 0) bubbleTop = pointY + 10;
          bubbleTop =
              bubbleTop.clamp(0.0, math.max(_height - bubbleHeight, 0.0));

          var bubbleLeft = pointX - bubbleWidth / 2;
          final maxLeft = constraints.maxWidth - bubbleWidth - 2;
          bubbleLeft = maxLeft <= 2 ? 2.0 : bubbleLeft.clamp(2.0, maxLeft);

          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTapDown: (details) {
                    if (plotWidth <= 0) return;
                    final dx = details.localPosition.dx - _leftReserved;
                    final ratio = (dx / plotWidth).clamp(0.0, 1.0);
                    // 窗口下标直接由比例换算，不再 +1（那是绝对月份的口径）。
                    onSelect((ratio * (points.length - 1)).round());
                  },
                  child: LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: (points.length - 1).toDouble(),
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
                                  _shortAmountLabel(value),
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
                              final index = value.round();
                              if (index < 0 || index >= points.length) {
                                return const SizedBox.shrink();
                              }
                              // 只标 5 个位置：首、3、6、9、末。
                              if (index % 3 != 0 &&
                                  index != points.length - 1) {
                                return const SizedBox.shrink();
                              }
                              final point = points[index];
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  formatAxisMonthLabel(
                                    point.monthKey,
                                    isFirst: index == 0,
                                    dense: false,
                                  ),
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: point.month == 1
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: point.month == 1
                                        ? AppColors.brand
                                        : palette.muted,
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
                            for (var i = 0; i < values.length; i++)
                              FlSpot(i.toDouble(), values[i]),
                          ],
                          isCurved: false,
                          color: AppColors.brand,
                          barWidth: 2.2,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: true,
                            checkToShowDot: (spot, barData) =>
                                spot.x.round() == safeIndex,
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
                ),
              ),
              Positioned(
                left: bubbleLeft,
                top: bubbleTop,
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
                          color:
                              const Color(0xFF18212F).withValues(alpha: 0.07),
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
                          '${selected.month}月支出',
                          style: TextStyle(fontSize: 10, color: palette.muted),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '¥${formatCents(selected.expenseCents)}',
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
          );
        },
      ),
    );
  }
}

/// 左刻度紧凑金额：12800 -> 12.8k。两图共用，保证网格线数值口径一致。
String _shortAmountLabel(double value) {
  if (value <= 0) return '0';
  if (value >= 1000) {
    final k = value / 1000;
    return '${k == k.roundToDouble() ? k.toInt() : k.toStringAsFixed(1)}k';
  }
  return value.round().toString();
}

// ---------------------------------------------------------------------------
// 预算 vs 实际（叠加柱）
// ---------------------------------------------------------------------------

class _BudgetTrendChart extends StatelessWidget {
  final AppPalette palette;
  final List<MonthBudgetPoint> points;
  final int? selectedIndex;
  final ValueChanged<int> onSelect;

  const _BudgetTrendChart({
    required this.palette,
    required this.points,
    required this.selectedIndex,
    required this.onSelect,
  });

  static const double _leftReserved = 26;
  static const double _height = 150;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox(height: _height);

    var peak = 0;
    for (final point in points) {
      peak = math.max(peak, point.expenseCents);
      if (point.hasBudget) peak = math.max(peak, point.budgetCents!);
    }
    final maxY = peak <= 0 ? 1000.0 : peak / 100 * 1.18;
    final interval = maxY / 3;

    return SizedBox(
      height: _height,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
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
                      _shortAmountLabel(value),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 9, color: palette.muted),
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 18,
                // 必须显式 interval: 1，否则 fl_chart 会按轴跨度自行抽稀，
                // 12 个月里只画出零星几个标签。
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 || index >= points.length) {
                    return const SizedBox.shrink();
                  }
                  final point = points[index];
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      formatAxisMonthLabel(
                        point.monthKey,
                        isFirst: index == 0,
                        dense: true,
                      ),
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: point.month == 1
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color:
                            point.month == 1 ? AppColors.brand : palette.muted,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            enabled: true,
            touchCallback: (event, response) {
              if (event is! FlTapUpEvent) return;
              final index = response?.spot?.touchedBarGroupIndex;
              if (index == null) return;
              onSelect(index);
            },
            // 必须显式关掉默认气泡，否则会叠在自绘提示卡之外再弹一个。
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (_, __, ___, ____) => null,
            ),
          ),
          barGroups: [
            for (var i = 0; i < points.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: points[i].expenseCents / 100,
                    width: 7,
                    borderRadius: BorderRadius.circular(3),
                    color: _foregroundColor(points[i], i),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: points[i].hasBudget,
                      toY: (points[i].budgetCents ?? 0) / 100,
                      color: palette.trendBudgetBg,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// 前景柱：无预算灰、超支红、其余品牌蓝；当月柱半透明提示「还在进行」。
  Color _foregroundColor(MonthBudgetPoint point, int index) {
    final base = !point.hasBudget
        ? palette.trendNoBudget
        : point.isOver
            ? AppColors.exp
            : AppColors.brand;
    final now = DateTime.now();
    final isCurrentMonth = point.year == now.year && point.month == now.month;
    final isLast = index == points.length - 1;
    return isCurrentMonth && isLast ? base.withValues(alpha: 0.55) : base;
  }
}

/// 未选中任何月份时占据提示卡槽位的汇总行。
class _TrendSummaryRow extends StatelessWidget {
  final AppPalette palette;
  final List<MonthBudgetPoint> points;

  const _TrendSummaryRow({required this.palette, required this.points});

  static const double _height = 44;

  @override
  Widget build(BuildContext context) {
    final withBudget = points.where((p) => p.hasBudget).toList();

    if (withBudget.isEmpty) {
      return Container(
        height: _height,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: palette.line, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '近 12 个月还没有设置预算',
              style: TextStyle(fontSize: 11.5, color: palette.ink),
            ),
            const SizedBox(height: 2),
            Text(
              '在首页或设置中设定后，这里会出现对比',
              style: TextStyle(fontSize: 9.5, color: palette.muted),
            ),
          ],
        ),
      );
    }

    var budgetSum = 0;
    var expenseSum = 0;
    var overCount = 0;
    for (final point in withBudget) {
      budgetSum += point.budgetCents!;
      expenseSum += point.expenseCents;
      if (point.isOver) overCount++;
    }
    final percent = budgetSum == 0 ? 0 : (expenseSum / budgetSum * 100).floor();

    return Container(
      height: _height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: palette.line, width: 0.5),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '已设预算 ${withBudget.length} 个月 · 合计执行 $percent%',
              style: TextStyle(
                fontSize: 11.5,
                color: palette.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (overCount > 0)
              TextSpan(
                text: ' · 超支 $overCount 个月',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.exp,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 点选某月后的提示卡：与汇总行同槽位、同高，切换时不引起图表跳动。
class _TrendTipRow extends StatelessWidget {
  final AppPalette palette;
  final MonthBudgetPoint point;
  final bool isCurrentMonth;
  final VoidCallback onTap;

  const _TrendTipRow({
    required this.palette,
    required this.point,
    required this.isCurrentMonth,
    required this.onTap,
  });

  static const double _height = 44;

  @override
  Widget build(BuildContext context) {
    final String left;
    Color leftColor;
    if (!point.hasBudget) {
      left = '${point.month}月 · 未设置预算';
      leftColor = palette.muted;
    } else if (point.isOver) {
      left = '${point.month}月 · 超支 ¥${formatCents(point.overCents)}';
      leftColor = palette.exp;
    } else {
      left = '${point.month}月 · 执行 ${point.percent}%';
      leftColor = palette.ink;
    }

    final right = point.hasBudget
        ? '¥${formatCents(point.expenseCents)} / ¥${formatCents(point.budgetCents!)}'
        : '支出 ¥${formatCents(point.expenseCents)}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: _height,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: palette.line, width: 0.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: left,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: leftColor,
                        ),
                      ),
                      if (isCurrentMonth)
                        TextSpan(
                          text: ' · 进行中',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: palette.muted,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                right,
                style: TextStyle(
                  fontSize: 10.5,
                  color: const Color(0xFF66738A),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 14, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendError extends StatelessWidget {
  final AppPalette palette;
  final VoidCallback onRetry;

  const _TrendError({required this.palette, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: palette.line, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '预算数据加载失败',
            style: TextStyle(fontSize: 11.5, color: palette.muted),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('重试', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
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
