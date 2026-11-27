import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../sheets/datetime_sheet.dart';
import '../widgets/category_tile.dart';
import '../widgets/common_widgets.dart';

class EntryPage extends ConsumerStatefulWidget {
  const EntryPage({super.key});

  @override
  ConsumerState<EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends ConsumerState<EntryPage> {
  String _type = typeExpense;
  String _amountText = '';
  String _categoryId = '';
  String _note = '';
  DateTime _occurredAt = DateTime.now();
  bool _saving = false;

  bool get _dirty => _amountText.isNotEmpty || _note.isNotEmpty;

  void _onKey(String key) {
    setState(() {
      var text = _amountText;
      if (key == 'back') {
        if (text.isNotEmpty) text = text.substring(0, text.length - 1);
      } else if (key == '.') {
        if (!text.contains('.')) text = text.isEmpty ? '0.' : '$text.';
      } else {
        if (text.contains('.') && text.split('.').last.length >= 2) return;
        if (text.replaceAll('.', '').length >= 9) return;
        text = text == '0' ? key : text + key;
      }
      _amountText = text;
    });
  }

  void _switchType(String type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _categoryId = '';
    });
  }

  Future<void> _pickDateTime() async {
    final result = await showDateTimeSheet(context, initial: _occurredAt);
    if (result != null && mounted) {
      setState(() => _occurredAt = result);
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final palette = AppPalette.of(context);
    final result = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: const Text('放弃这笔记录？'),
        content: Text(
          '已填写的内容不会被保存。',
          style: TextStyle(fontSize: 13, color: palette.muted, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('继续编辑'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: palette.exp),
            child: const Text('放弃'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _close() async {
    if (await _confirmDiscard() && mounted) {
      context.pop();
    }
  }

  Future<void> _save(List<CategoryRecord> categories) async {
    if (_saving) return;
    final cents = parseAmountToCents(_amountText);
    if (cents == null || cents <= 0) {
      _snack('请输入大于 0 的金额');
      return;
    }
    if (_categoryId.isEmpty) {
      _snack('请选择一个分类');
      return;
    }
    CategoryRecord? category;
    for (final item in categories) {
      if (item.id == _categoryId) {
        category = item;
        break;
      }
    }
    if (category == null) {
      _snack('请选择一个分类');
      return;
    }

    setState(() => _saving = true);
    final now = nowIso();
    final record = TransactionRecord(
      id: const Uuid().v4(),
      type: _type,
      amountCents: cents,
      categoryId: _categoryId,
      note: _note.trim().isEmpty ? null : _note.trim(),
      occurredAt: toIsoWithOffset(_occurredAt),
      createdAt: now,
      updatedAt: now,
    );
    await ref.read(repositoryProvider).addTransaction(record);
    if (!mounted) return;
    ref.read(undoProvider.notifier).state = UndoState(
      record: record,
      category: category,
      expiresAt: DateTime.now().add(const Duration(seconds: 5)),
    );
    context.pop();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final allCategories =
        ref.watch(categoriesProvider).asData?.value ?? <CategoryRecord>[];
    final visible = allCategories.where((item) => item.type == _type).toList();

    if (_categoryId.isEmpty && visible.isNotEmpty) {
      _categoryId = visible.first.id;
    }

    final amountColor = _type == typeExpense ? palette.exp : palette.inc;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _close();
      },
      child: Scaffold(
        backgroundColor: palette.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: ScreenHead(
                  leading: SquareIconButton(
                    icon: Icons.close_rounded,
                    semanticLabel: '关闭',
                    onTap: _close,
                  ),
                  title: Center(
                    child: Text(
                      '记一笔',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  trailing: const SizedBox(width: 32),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _Segmented(
                  type: _type,
                  palette: palette,
                  onChanged: _switchType,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        '¥ ${_amountText.isEmpty ? '0' : formatAmountInput(_amountText)}',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.8,
                          color: amountColor,
                          height: 1.1,
                        ),
                      ),
                    ),
                    CategoryGrid(
                      categories: visible,
                      selectedId: _categoryId,
                      onSelected: (id) => setState(() => _categoryId = id),
                    ),
                    const SizedBox(height: 8),
                    NoteField(
                      initial: _note,
                      onChanged: (value) => _note = value,
                    ),
                    _DateField(
                      value: formatFieldDateTime(_occurredAt),
                      palette: palette,
                      onTap: _pickDateTime,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                decoration: BoxDecoration(
                  color: palette.bg,
                  border: Border(
                    top: BorderSide(
                        color: palette.line.withValues(alpha: 0.6), width: 0.5),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Keypad(onKey: _onKey),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving ? null : () => _save(visible),
                        child: Text(_saving ? '保存中…' : '保存这笔'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final String type;
  final AppPalette palette;
  final ValueChanged<String> onChanged;

  const _Segmented({
    required this.type,
    required this.palette,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color:
            palette.isDark ? const Color(0xFF232D3C) : const Color(0xFFF1F4F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _segment('支出', typeExpense, palette.exp),
          _segment('收入', typeIncome, palette.inc),
        ],
      ),
    );
  }

  Widget _segment(String label, String value, Color activeColor) {
    final active = type == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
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
}

class _DateField extends StatelessWidget {
  final String value;
  final AppPalette palette;
  final VoidCallback onTap;

  const _DateField({
    required this.value,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: palette.line, width: 0.5),
          ),
        ),
        child: Row(
          children: [
            Text('日期', style: TextStyle(fontSize: 12, color: palette.muted)),
            const Spacer(),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 16, color: palette.muted),
          ],
        ),
      ),
    );
  }
}
