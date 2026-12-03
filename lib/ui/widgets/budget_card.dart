import 'package:flutter/material.dart';

import '../../core/budget.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../theme/app_theme.dart';
import 'dashed_border.dart';

/// P27 首页当月预算卡片，四种视觉状态：
/// 加载骨架 / 未设置（蓝虚线）/ 已关闭（灰虚线）/ 已设置（正常·接近上限·超支）。
class BudgetCard extends StatelessWidget {
  final MonthBudget? record;
  final bool loading;
  final int expenseCents;
  final VoidCallback onTap;

  const BudgetCard({
    super.key,
    required this.record,
    required this.loading,
    required this.expenseCents,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    if (loading && record == null) {
      return _Skeleton(palette: palette);
    }
    if (record == null) {
      return _EmptyCard(
        palette: palette,
        title: '设置本月预算',
        subtitle: '给这个月定个花钱上限',
        onTap: onTap,
      );
    }
    if (record!.isCleared) {
      return _EmptyCard(
        palette: palette,
        title: '本月未设预算',
        subtitle: '本月已关闭预算，点击恢复',
        closed: true,
        onTap: onTap,
      );
    }

    final summary = buildBudgetSummary(
      budgetCents: record!.effectiveCents,
      usedCents: expenseCents,
    );
    if (summary.isUnset) {
      return _EmptyCard(
        palette: palette,
        title: '设置本月预算',
        subtitle: '给这个月定个花钱上限',
        onTap: onTap,
      );
    }
    return _FilledCard(
      palette: palette,
      month: record!.month,
      summary: summary,
      loadingExpense: loading,
      onTap: onTap,
    );
  }
}

/// 未设置 / 已关闭共用的虚线引导卡。
class _EmptyCard extends StatelessWidget {
  final AppPalette palette;
  final String title;
  final String subtitle;
  final bool closed;
  final VoidCallback onTap;

  const _EmptyCard({
    required this.palette,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.closed = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = closed ? const Color(0xFF8A95A6) : palette.brand;
    final border = closed
        ? (palette.isDark ? const Color(0xFF3A465B) : const Color(0xFFD8DEE8))
        : (palette.isDark
            ? const Color(0xFF2F4A8C)
            : const Color(0xFF6E92F0));
    final bg = closed
        ? palette.surface
        : (palette.isDark ? const Color(0xFF1A2334) : const Color(0xFFF5F8FF));
    final subColor =
        closed ? const Color(0xFF8A95A6) : const Color(0xFF7E8CA6);

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DashedRoundedBox(
        color: border.withValues(alpha: closed ? 1 : 0.42),
        background: bg,
        radius: AppRadius.card,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Icon(
                      closed
                          ? Icons.track_changes_rounded
                          : Icons.track_changes_rounded,
                      size: 18,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: closed
                                ? const Color(0xFF5E6B7E)
                                : palette.brand,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 10, color: subColor),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: closed
                        ? const Color(0xFFB4BECB)
                        : const Color(0xFF9DB2E8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 已设置预算：预算 / 剩余 / 已用 / 百分比 + 进度条。
class _FilledCard extends StatelessWidget {
  final AppPalette palette;
  final int month;
  final BudgetSummary summary;
  final bool loadingExpense;
  final VoidCallback onTap;

  const _FilledCard({
    required this.palette,
    required this.month,
    required this.summary,
    required this.loadingExpense,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isWarn = summary.status == BudgetStatus.warning;
    final isOver = summary.isOver;

    final bg = isOver
        ? palette.overSoft
        : isWarn
            ? palette.warnSoft
            : palette.surface;
    final border = isOver
        ? palette.overLine
        : isWarn
            ? palette.warnLine
            : palette.line;
    final accent = isOver
        ? palette.exp
        : isWarn
            ? palette.warn
            : palette.brand;

    final remainText = loadingExpense
        ? '—'
        : isOver
            ? '超支 ¥${formatCents(summary.overCents)}'
            : '剩余 ¥${formatCents(summary.remainingCents)}';

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$month月预算',
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
                    ),
                    Row(
                      children: [
                        Text(
                          '修改',
                          style: TextStyle(
                              fontSize: 10.5, color: palette.muted),
                        ),
                        Icon(Icons.chevron_right_rounded,
                            size: 13, color: palette.muted),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        '¥${formatCents(summary.budgetCents!)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                          letterSpacing: -0.3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      remainText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isOver || isWarn
                            ? accent
                            : const Color(0xFF5E6B7E),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: loadingExpense ? 0 : summary.barRatio,
                    minHeight: 6,
                    backgroundColor: palette.isDark
                        ? const Color(0xFF2B3648)
                        : const Color(0xFFE8ECF2),
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      loadingExpense
                          ? '已用 —'
                          : '已用 ¥${formatCents(summary.usedCents)}',
                      style:
                          TextStyle(fontSize: 10, color: palette.muted),
                    ),
                    Text(
                      loadingExpense ? '—' : '${summary.percent}%',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isOver || isWarn
                            ? accent
                            : const Color(0xFF66738A),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (!loadingExpense && isOver) ...[
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(Icons.error_outline_rounded,
                          size: 11, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        '本月已超出预算',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ] else if (!loadingExpense &&
                    summary.status == BudgetStatus.warning &&
                    summary.remainingCents == 0) ...[
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 11, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        '预算已用完',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 加载骨架：避免先闪一下「未设置」。
class _Skeleton extends StatelessWidget {
  final AppPalette palette;

  const _Skeleton({required this.palette});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        height: 92,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: palette.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _bar(palette, width: 56, height: 10),
            const SizedBox(height: 10),
            _bar(palette, width: 120, height: 18),
            const Spacer(),
            _bar(palette, width: double.infinity, height: 6),
          ],
        ),
      ),
    );
  }

  Widget _bar(AppPalette palette, {required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: palette.isDark
            ? const Color(0xFF232D3C)
            : const Color(0xFFEAEEF5),
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}
