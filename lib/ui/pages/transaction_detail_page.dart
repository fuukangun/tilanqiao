import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../dialogs/app_dialogs.dart';
import '../sheets/datetime_sheet.dart';
import '../widgets/category_tile.dart';
import '../widgets/app_snack.dart';
import '../widgets/common_widgets.dart';

/// P05 流水详情 / P06 编辑（在详情页内切换，以视觉稿为准）。
class TransactionDetailPage extends ConsumerStatefulWidget {
  final String id;
  final bool startInEdit;

  const TransactionDetailPage({
    super.key,
    required this.id,
    this.startInEdit = false,
  });

  @override
  ConsumerState<TransactionDetailPage> createState() =>
      _TransactionDetailPageState();
}

class _TransactionDetailPageState extends ConsumerState<TransactionDetailPage> {
  late bool _editing = widget.startInEdit;

  String _type = typeExpense;
  String _categoryId = '';
  DateTime _occurredAt = DateTime.now();
  bool _initialized = false;
  bool _saving = false;

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _seed(TransactionRecord record) {
    if (_initialized) return;
    _initialized = true;
    _type = record.type;
    _categoryId = record.categoryId;
    _occurredAt = parseIso(record.occurredAt).toLocal();
    _amountController.text = (record.amountCents / 100).toStringAsFixed(2);
    // 旧数据/导入的备份可能带着超长备注，进编辑器时先截断，
    // 否则输入框会一直停在超限状态，用户删字才能继续输入。
    _noteController.text =
        (record.note ?? '').characters.take(noteMaxLength).toString();
  }

  void _resetDraft(TransactionRecord record) {
    _initialized = false;
    _seed(record);
  }

  Future<void> _pickDateTime() async {
    final result = await showDateTimeSheet(context, initial: _occurredAt);
    if (result != null && mounted) setState(() => _occurredAt = result);
  }

  Future<void> _save(TransactionRecord record) async {
    if (_saving) return;
    final cents = parseAmountToCents(_amountController.text);
    if (cents == null || cents <= 0) {
      _snack('请输入大于 0 的金额');
      return;
    }
    if (_categoryId.isEmpty) {
      _snack('请选择一个分类');
      return;
    }
    setState(() => _saving = true);
    final updated = record.copyWith(
      type: _type,
      amountCents: cents,
      categoryId: _categoryId,
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
      occurredAt: toIsoWithOffset(_occurredAt),
      updatedAt: nowIso(),
    );
    await ref.read(repositoryProvider).updateTransaction(updated);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _editing = false;
    });
    _snack('已保存修改');
  }

  Future<void> _delete(TransactionRecord record) async {
    final confirmed = await showDeleteTransactionDialog(context);
    if (!confirmed || !mounted) return;
    await ref.read(repositoryProvider).deleteTransaction(record.id);
    if (!mounted) return;
    context.pop();
  }

  Future<void> _copyId(String id) async {
    await Clipboard.setData(ClipboardData(text: id));
    if (!mounted) return;
    _snack('流水 ID 已复制');
  }

  void _snack(String message) {
    showAppSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final async = ref.watch(transactionByIdProvider(widget.id));
    final record = async.asData?.value;

    if (async.isLoading && record == null) {
      return Scaffold(
        backgroundColor: palette.bg,
        body: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (record == null) {
      return Scaffold(
        backgroundColor: palette.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: _head(palette, null),
              ),
              const Expanded(
                child: EmptyState(
                  icon: Icons.delete_outline_rounded,
                  message: '这笔流水已不存在\n可能已被删除或导入覆盖',
                ),
              ),
            ],
          ),
        ),
      );
    }

    _seed(record);

    final categories =
        ref.watch(categoriesProvider).asData?.value ?? <CategoryRecord>[];
    CategoryRecord? category;
    for (final item in categories) {
      if (item.id == record.categoryId) {
        category = item;
        break;
      }
    }
    final visibleCategories =
        categories.where((item) => item.type == _type).toList();
    CategoryRecord? editingCategory;
    for (final item in categories) {
      if (item.id == _categoryId) {
        editingCategory = item;
        break;
      }
    }

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: _head(palette, record),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  24 + MediaQuery.of(context).viewInsets.bottom,
                ),
                children: _editing
                    ? _buildEditor(
                        palette, record, visibleCategories, editingCategory)
                    : _buildViewer(palette, record, category),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _head(AppPalette palette, TransactionRecord? record) {
    return ScreenHead(
      leading: SquareIconButton(
        icon: Icons.arrow_back_ios_new_rounded,
        semanticLabel: '返回',
        onTap: () {
          if (_editing && record != null) {
            setState(() {
              _editing = false;
              _resetDraft(record);
            });
          } else {
            context.pop();
          }
        },
      ),
      title: Center(
        child: Text(
          '流水详情',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
      ),
      trailing: record == null
          ? const SizedBox(width: 32)
          : SquareIconButton(
              icon: _editing ? Icons.close_rounded : Icons.edit_outlined,
              semanticLabel: _editing ? '取消编辑' : '编辑',
              onTap: () {
                setState(() {
                  if (_editing) {
                    _resetDraft(record);
                    _editing = false;
                  } else {
                    _editing = true;
                  }
                });
              },
            ),
    );
  }

  // -------------------------------------------------------------------------
  // 只读视图
  // -------------------------------------------------------------------------

  List<Widget> _buildViewer(
    AppPalette palette,
    TransactionRecord record,
    CategoryRecord? category,
  ) {
    final isExpense = record.isExpense;

    return [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Column(
          children: [
            CategoryTile(category: category, size: 46, radius: 15),
            const SizedBox(height: 9),
            Text(
              '${category?.name ?? '已删除分类'} · ${isExpense ? '支出' : '收入'}',
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
            const SizedBox(height: 4),
            Text(
              formatSignedCents(record.amountCents, isExpense: isExpense),
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.5,
                color: isExpense ? palette.exp : palette.inc,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              formatDate(record.occurredAt),
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      _card(
        palette,
        child: Column(
          children: [
            InfoField(
              label: '备注',
              value: (record.note?.trim().isEmpty ?? true)
                  ? '—'
                  : record.note!.trim(),
            ),
            GestureDetector(
              onTap: category == null
                  ? null
                  : () => context.push('/categories?focus=${category.id}'),
              behavior: HitTestBehavior.opaque,
              child: InfoField(
                label: '分类',
                value: category?.name ?? '已删除分类',
                valueWidget: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      category?.name ?? '已删除分类',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.ink,
                      ),
                    ),
                    if (category != null) ...[
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 14, color: palette.muted),
                    ],
                  ],
                ),
              ),
            ),
            InfoField(label: '创建时间', value: formatIsoSecond(record.createdAt)),
            InfoField(
              label: '最后修改',
              value: formatIsoSecond(record.updatedAt),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      _card(
        palette,
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
        child: GestureDetector(
          onLongPress: () => _copyId(record.id),
          behavior: HitTestBehavior.opaque,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '流水 ID · 长按复制',
                style: TextStyle(fontSize: 10, color: palette.muted),
              ),
              const SizedBox(height: 4),
              Text(
                record.id,
                style: TextStyle(
                  fontSize: 11,
                  color: palette.ink,
                  letterSpacing: 0.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => setState(() => _editing = true),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('编辑这笔'),
        ),
      ),
      const SizedBox(height: 8),
      _ghostButton(palette, '删除', () => _delete(record)),
    ];
  }

  // -------------------------------------------------------------------------
  // 编辑视图
  // -------------------------------------------------------------------------

  List<Widget> _buildEditor(
    AppPalette palette,
    TransactionRecord record,
    List<CategoryRecord> visibleCategories,
    CategoryRecord? editingCategory,
  ) {
    final amountColor = _type == typeExpense ? palette.exp : palette.inc;

    return [
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: palette.isDark
              ? const Color(0xFF232D3C)
              : const Color(0xFFF1F4F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            _segment(palette, '支出', typeExpense, palette.exp),
            _segment(palette, '收入', typeIncome, palette.inc),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              '¥',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: amountColor,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.6,
                  color: amountColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: '0.00',
                ),
              ),
            ),
          ],
        ),
      ),
      CategoryGrid(
        // 换类型时整棵子树重建，让网格内部滚动回到顶部。
        key: ValueKey(_type),
        categories: visibleCategories,
        selectedId: _categoryId,
        onSelected: (id) => setState(() => _categoryId = id),
      ),
      const SizedBox(height: 6),
      NoteField(
        controller: _noteController,
        minHeight: 38,
      ),
      GestureDetector(
        onTap: _pickDateTime,
        behavior: HitTestBehavior.opaque,
        child: InfoField(
          label: '日期',
          value: formatFieldDateTime(_occurredAt),
          valueWidget: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                formatFieldDateTime(_occurredAt),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: palette.ink,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right, size: 14, color: palette.muted),
            ],
          ),
        ),
      ),
      InfoField(
        label: '分类',
        value: editingCategory?.name ?? '未选择',
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _saving ? null : () => _save(record),
          child: Text(_saving ? '保存中…' : '保存修改'),
        ),
      ),
      const SizedBox(height: 8),
      _ghostButton(palette, '取消', () {
        setState(() {
          _resetDraft(record);
          _editing = false;
        });
      }),
    ];
  }

  Widget _segment(
      AppPalette palette, String label, String value, Color activeColor) {
    final active = _type == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (active) return;
          setState(() {
            _type = value;
            _categoryId = '';
          });
        },
        child: Container(
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? palette.card : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? activeColor : palette.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(
    AppPalette palette, {
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(13, 4, 13, 4),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: palette.line, width: 0.5),
      ),
      child: child,
    );
  }

  Widget _ghostButton(AppPalette palette, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(AppRadius.buttonSmall),
          border: Border.all(
            color:
                palette.isDark ? const Color(0xFF4A2A2A) : AppColors.ghostLine,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: palette.exp,
          ),
        ),
      ),
    );
  }
}
