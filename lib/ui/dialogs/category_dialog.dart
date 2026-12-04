import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../theme/app_theme.dart';
import '../widgets/category_icon.dart';

class CategoryDialogResult {
  final CategoryRecord? save;
  final bool delete;

  const CategoryDialogResult.save(this.save) : delete = false;
  const CategoryDialogResult.delete()
      : save = null,
        delete = true;
}

const List<String> _iconOptions = [
  'restaurant',
  'car',
  'bag',
  'home',
  'play',
  'cross',
  'book',
  'gift',
  'plane',
  'bed',
  'case',
  'star',
  'trend',
  'receipt',
  'shield',
  'phone',
  'redpacket',
  'coffee',
  'cashback',
  'dots',
];

const List<String> _colorOptions = [
  '#E24B4A',
  '#378ADD',
  '#7F77DD',
  '#12A150',
  '#BA7517',
  '#D4537E',
  '#0F6E56',
  '#888780',
];

/// P17 分类编辑弹窗：名称、图标、颜色与删除。
///
/// [usageCount] 是该分类下未删除的流水笔数：大于 0 时不允许删除，
/// 点击删除只给出原因说明，避免历史流水失去归属。
Future<CategoryDialogResult?> showCategoryDialog(
  BuildContext context, {
  CategoryRecord? category,
  required String type,
  required List<CategoryRecord> siblings,
  int usageCount = 0,
}) {
  return showDialog<CategoryDialogResult>(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0x57121823),
    builder: (context) => _CategoryDialog(
      category: category,
      type: type,
      siblings: siblings,
      usageCount: usageCount,
    ),
  );
}

class _CategoryDialog extends StatefulWidget {
  final CategoryRecord? category;
  final String type;
  final List<CategoryRecord> siblings;
  final int usageCount;

  const _CategoryDialog({
    required this.category,
    required this.type,
    required this.siblings,
    required this.usageCount,
  });

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _nameController =
      TextEditingController(text: widget.category?.name ?? '');
  late String _icon = widget.category?.icon ?? 'dots';
  late String _color = widget.category?.color ?? '#888780';
  String? _error;

  bool get _isNew => widget.category == null;

  bool get _canDelete => widget.usageCount == 0;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入分类名称');
      return;
    }
    if (name.runes.length > 12) {
      setState(() => _error = '名称最多 12 个字');
      return;
    }
    final duplicated = widget.siblings.any(
      (item) => item.id != widget.category?.id && item.name == name,
    );
    if (duplicated) {
      setState(() => _error = '同类型下已存在同名分类');
      return;
    }

    final now = DateTime.now().toIso8601String();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final record = CategoryRecord(
      id: widget.category?.id ??
          '${widget.type == typeExpense ? 'exp' : 'inc'}_$stamp',
      name: name,
      type: widget.type,
      icon: _icon,
      color: _color,
      sortOrder: widget.category?.sortOrder ?? (widget.siblings.length + 1),
      createdAt: widget.category?.createdAt ?? now,
      updatedAt: now,
      deletedAt: null,
    );
    Navigator.of(context).pop(CategoryDialogResult.save(record));
  }

  Future<void> _delete() async {
    if (!_canDelete) {
      await showDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierColor: const Color(0x57121823),
        builder: (context) => AlertDialog(
          backgroundColor: AppPalette.of(context).card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.dialog),
          ),
          title: const Text('无法删除', style: TextStyle(fontSize: 15)),
          content: Text(
            '该分类下还有 ${widget.usageCount} 条流水。\n'
            '请先把这些流水改到其他分类或删除，再删除本分类。',
            style: TextStyle(
              fontSize: 12,
              color: AppPalette.of(context).muted,
              height: 1.6,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierColor: const Color(0x57121823),
      builder: (context) => AlertDialog(
        backgroundColor: AppPalette.of(context).card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        title: const Text('删除这个分类？', style: TextStyle(fontSize: 15)),
        content: Text(
          '该分类下没有流水，删除后不再出现在记账与统计中。',
          style: TextStyle(
            fontSize: 12,
            color: AppPalette.of(context).muted,
            height: 1.6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
                foregroundColor: AppPalette.of(context).exp),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop(const CategoryDialogResult.delete());
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: 288,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF18212F).withValues(alpha: 0.18),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isNew ? '新增分类' : '编辑分类',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.close_rounded,
                          size: 14, color: palette.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _label(palette, '名称'),
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: _error == null ? palette.line : palette.exp,
                    width: 0.5,
                  ),
                ),
                child: Center(
                  child: TextField(
                    controller: _nameController,
                    autofocus: _isNew,
                    maxLength: 12,
                    style: TextStyle(fontSize: 12.5, color: palette.ink),
                    decoration: InputDecoration(
                      counterText: '',
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '例如：餐饮',
                      hintStyle:
                          TextStyle(fontSize: 12.5, color: palette.muted),
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 10.5, color: palette.exp),
                  ),
                ),
              const SizedBox(height: 11),
              _label(palette, '图标'),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final icon in _iconOptions)
                    _IconOption(
                      icon: icon,
                      color: colorByHex(_color, palette.muted),
                      selected: _icon == icon,
                      palette: palette,
                      onTap: () => setState(() => _icon = icon),
                    ),
                ],
              ),
              const SizedBox(height: 11),
              _label(palette, '颜色'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hex in _colorOptions)
                    GestureDetector(
                      onTap: () => setState(() => _color = hex),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: colorByHex(hex, palette.muted),
                          shape: BoxShape.circle,
                          border: _color == hex
                              ? Border.all(color: palette.card, width: 2)
                              : null,
                          boxShadow: _color == hex
                              ? [
                                  BoxShadow(
                                    color: colorByHex(hex, palette.muted)
                                        .withValues(alpha: 0.45),
                                    blurRadius: 0,
                                    spreadRadius: 3,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (!_isNew) ...[
                    Expanded(
                      child: GestureDetector(
                        onTap: _delete,
                        child: Container(
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: palette.card,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: palette.line, width: 0.5),
                          ),
                          child: Text(
                            '删除',
                            style: TextStyle(
                              fontSize: 12,
                              color: _canDelete ? palette.exp : palette.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: _saveButton(palette)),
                  ] else
                    Expanded(child: _saveButton(palette)),
                ],
              ),
              if (!_isNew && !_canDelete) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 12,
                      color: palette.muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '该分类下有 ${widget.usageCount} 条流水，不能删除',
                        style: TextStyle(fontSize: 10.5, color: palette.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _saveButton(AppPalette palette) {
    return GestureDetector(
      onTap: _save,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.brand,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          '保存',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _label(AppPalette palette, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, color: palette.muted),
      ),
    );
  }
}

class _IconOption extends StatelessWidget {
  final String icon;
  final Color color;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _IconOption({
    required this.icon,
    required this.color,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.tileBg(color),
          borderRadius: BorderRadius.circular(AppRadius.tileSmall),
          border: selected ? Border.all(color: color, width: 2) : null,
        ),
        child: CategoryIcon(icon, size: 17, color: color),
      ),
    );
  }
}
