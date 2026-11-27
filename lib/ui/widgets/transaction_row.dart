import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../theme/app_theme.dart';
import 'category_tile.dart';

/// 流水行。首页用 [compact] = false（分类名 + 时间·备注），
/// 明细用 [compact] = true（分类·备注 + 时间）。
class TransactionRow extends StatelessWidget {
  final TransactionRecord transaction;
  final CategoryRecord? category;
  final VoidCallback? onTap;
  final bool compact;
  final Widget? trailing;

  const TransactionRow({
    super.key,
    required this.transaction,
    required this.category,
    this.onTap,
    this.compact = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isExpense = transaction.isExpense;
    final amountColor = isExpense ? palette.exp : palette.inc;
    final name = category?.name ?? '已删除分类';
    final note = transaction.note?.trim() ?? '';
    final time = formatRelativeDateTime(transaction.occurredAt);

    final title = compact ? (note.isEmpty ? name : '$name · $note') : name;
    final subtitle = compact ? time : (note.isEmpty ? time : '$time · $note');

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: compact ? 9 : 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
                color: palette.line.withValues(alpha: 0.55), width: 0.5),
          ),
        ),
        child: Row(
          children: [
            CategoryTile(
              category: category,
              size: compact ? 34 : 38,
              radius: compact ? 11 : AppRadius.tile,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatSignedCents(transaction.amountCents, isExpense: isExpense),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: amountColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
