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
import '../widgets/app_snack.dart';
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

  /// 金额用一个只读 TextField 承载，只是为了拿到原生光标：
  /// 它不建立输入法连接（readOnly 时 Flutter 不会 openInputConnection），
  /// 所以点上去不会弹系统数字键盘，敲数字仍然由下面的自定义键盘负责。
  /// 好处是光标位置、闪烁节奏和详情页的编辑态完全一致。
  final TextEditingController _amountController = TextEditingController();
  final FocusNode _amountFocus = FocusNode();

  /// 备注框的焦点。备注有焦点就收起数字键盘，把屏幕让给系统输入法。
  final FocusNode _noteFocus = FocusNode();
  bool _noteFocused = false;

  /// 金额显示文本：空的时候也显示「¥ 0」，和视觉稿一致。
  String get _amountLabel =>
      '¥ ${_amountText.isEmpty ? '0' : formatAmountInput(_amountText)}';

  /// 把 [_amountText] 同步到只读输入框，并把光标钉在末尾 ——
  /// 数字永远是从右边追加的，光标停在中途会误导人。
  void _syncAmount() {
    final text = _amountLabel;
    _amountController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  void initState() {
    super.initState();
    _syncAmount();
    _noteFocus.addListener(_onNoteFocusChange);
  }

  @override
  void dispose() {
    _noteFocus.removeListener(_onNoteFocusChange);
    _noteFocus.dispose();
    _amountFocus.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _onNoteFocusChange() {
    if (!mounted) return;
    final focused = _noteFocus.hasFocus;
    if (focused == _noteFocused) return;
    setState(() => _noteFocused = focused);
    if (focused) return;
    // 备注写完把光标还给金额：这时数字键盘已经回来了，
    // 光标要是悬空，会看不出接下来敲的数字进哪里。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _amountFocus.requestFocus();
    });
  }

  /// 点金额区域：把焦点从备注抢回来，输入法随之收起、数字键盘回来。
  void _focusAmount() {
    if (_noteFocused) _noteFocus.unfocus();
    _amountFocus.requestFocus();
  }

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
    _syncAmount();
  }

  void _switchType(String type) {
    if (type == _type) return;
    _noteFocus.unfocus();
    setState(() {
      _type = type;
      _categoryId = '';
    });
  }

  Future<void> _pickDateTime() async {
    _noteFocus.unfocus();
    final result = await showDateTimeSheet(context, initial: _occurredAt);
    if (!mounted) return;
    // 弹层关掉后把光标还给金额：数字键盘一直在，光标不回来会看不出敲哪儿。
    // 这一步不能只靠备注失焦时的回调 —— 那时弹层正盖在上面，拿不到焦点。
    _amountFocus.requestFocus();
    if (result != null) {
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
    showAppSnack(context, message);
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
                    // 金额区域整块可点：写备注写到一半想改金额，点一下就行，
                    // 不用先找输入法上的「完成」。
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _focusAmount,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: TextField(
                          key: const Key('entry-amount'),
                          controller: _amountController,
                          focusNode: _amountFocus,
                          // 只读 + 显示光标：有原生光标，但不弹输入法。
                          readOnly: true,
                          showCursor: true,
                          autofocus: true,
                          // 关掉选择，否则长按会弹复制菜单、拖出选择手柄
                          enableInteractiveSelection: false,
                          cursorColor: amountColor,
                          cursorWidth: 2.4,
                          cursorHeight: 34,
                          cursorRadius: const Radius.circular(2),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.8,
                            color: amountColor,
                            height: 1.1,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ),
                    CategoryGrid(
                      // 换类型时整棵子树重建，让网格内部滚动回到顶部；
                      // 复用同一 ScrollPosition 会把旧偏移带过来。
                      key: ValueKey(_type),
                      categories: visible,
                      selectedId: _categoryId,
                      onSelected: (id) {
                        _noteFocus.unfocus();
                        setState(() => _categoryId = id);
                      },
                    ),
                    const SizedBox(height: 8),
                    NoteField(
                      focusNode: _noteFocus,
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
                    // 写备注时收起数字键盘：两套键盘同时在场会互相压住，
                    // 而且都能点，很容易把数字敲进金额里。
                    if (!_noteFocused) ...[
                      Keypad(onKey: _onKey),
                      const SizedBox(height: 8),
                    ],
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
