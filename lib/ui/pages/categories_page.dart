import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../dialogs/category_dialog.dart';
import '../widgets/category_tile.dart';
import '../widgets/common_widgets.dart';

/// P10 分类管理：支出/收入切换、拖动排序、点击编辑、新增。
class CategoriesPage extends ConsumerStatefulWidget {
  final String? focusId;

  const CategoriesPage({super.key, this.focusId});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  String _type = typeExpense;
  bool _seeded = false;

  Future<void> _openEditor(
    List<CategoryRecord> all,
    Map<String, int> usage,
    CategoryRecord? category,
  ) async {
    final siblings = all.where((item) => item.type == _type).toList();
    final used = category == null ? 0 : (usage[category.id] ?? 0);
    final result = await showCategoryDialog(
      context,
      category: category,
      type: _type,
      siblings: siblings,
      usageCount: used,
    );
    if (result == null || !mounted) return;

    final repository = ref.read(repositoryProvider);
    if (result.delete && category != null) {
      final removed = await repository.deleteCategory(category.id);
      if (!mounted) return;
      _snack(removed
          ? '已删除分类「${category.name}」'
          : '该分类下还有流水，不能删除');
      return;
    }
    final record = result.save;
    if (record == null) return;
    await repository.saveCategory(record);
    if (!mounted) return;
    _snack('已保存分类「${record.name}」');
  }

  Future<void> _reorder(
      List<CategoryRecord> items, int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final ordered = List<CategoryRecord>.from(items);
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);
    final orders = <String, int>{
      for (var i = 0; i < ordered.length; i++) ordered[i].id: i + 1,
    };
    await ref.read(repositoryProvider).updateSortOrders(orders);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? <CategoryRecord>[];
    final usage =
        ref.watch(categoryUsageProvider).asData?.value ?? <String, int>{};

    if (!_seeded && widget.focusId != null) {
      _seeded = true;
      for (final item in categories) {
        if (item.id == widget.focusId) {
          _type = item.type;
          break;
        }
      }
    }

    // 与数据库 ORDER BY 保持一致：sort_order 重复时按创建时间、ID 兜底，
    // 避免 List.sort 不稳定导致界面顺序与导出顺序不一致。
    final items = categories.where((item) => item.type == _type).toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        if (byOrder != 0) return byOrder;
        final byCreated = a.createdAt.compareTo(b.createdAt);
        if (byCreated != 0) return byCreated;
        return a.id.compareTo(b.id);
      });

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: ScreenHead(
                leading: SquareIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  semanticLabel: '返回',
                  onTap: () => context.pop(),
                ),
                title: Center(
                  child: Text(
                    '分类管理',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
                trailing: TextButton(
                  onPressed: () => _openEditor(categories, usage, null),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('＋ 新增'),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: palette.isDark
                      ? const Color(0xFF232D3C)
                      : const Color(0xFFF1F4F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _tab(palette, '支出', typeExpense, palette.exp),
                    _tab(palette, '收入', typeIncome, palette.inc),
                  ],
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? EmptyState(
                      icon: Icons.category_outlined,
                      message: '还没有分类\n点右上角「新增」创建一个',
                      actionLabel: '新增分类',
                      onAction: () => _openEditor(categories, usage, null),
                    )
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      buildDefaultDragHandles: false,
                      itemCount: items.length + 1,
                      onReorder: (oldIndex, newIndex) {
                        if (oldIndex >= items.length) return;
                        if (newIndex > items.length) newIndex = items.length;
                        _reorder(items, oldIndex, newIndex);
                      },
                      itemBuilder: (context, index) {
                        if (index == items.length) {
                          return Padding(
                            key: const ValueKey('footer'),
                            padding: const EdgeInsets.only(top: 14),
                            child: Text(
                              '长按左侧手柄拖动排序 · 点击分类项进入编辑',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: palette.muted,
                                height: 1.6,
                              ),
                            ),
                          );
                        }
                        final item = items[index];
                        return _CategoryRow(
                          key: ValueKey(item.id),
                          index: index,
                          category: item,
                          count: usage[item.id] ?? 0,
                          palette: palette,
                          highlighted: item.id == widget.focusId,
                          onTap: () => _openEditor(categories, usage, item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(
      AppPalette palette, String label, String value, Color activeColor) {
    final active = _type == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (active) return;
          setState(() => _type = value);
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
}

class _CategoryRow extends StatelessWidget {
  final int index;
  final CategoryRecord category;
  final int count;
  final AppPalette palette;
  final bool highlighted;
  final VoidCallback onTap;

  const _CategoryRow({
    super.key,
    required this.index,
    required this.category,
    required this.count,
    required this.palette,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: highlighted ? palette.brandSoft : Colors.transparent,
        border: Border(
          bottom: BorderSide(
            color: palette.line.withValues(alpha: 0.7),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 10, 12),
              child: Icon(
                Icons.drag_indicator_rounded,
                size: 17,
                color: const Color(0xFFBCC5D2),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    CategoryTile(category: category, size: 34, radius: 11),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: palette.ink),
                      ),
                    ),
                    Text(
                      '$count 笔',
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right,
                      size: 15,
                      color: Color(0xFFAAB5C4),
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
}
