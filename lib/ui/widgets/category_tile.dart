import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../theme/app_theme.dart';
import 'category_icon.dart';

/// 分类图标：12px 圆角方块 + 分类色图标，对应视觉稿 .tile。
class CategoryTile extends StatelessWidget {
  final CategoryRecord? category;
  final double size;
  final double radius;
  final bool selected;

  const CategoryTile({
    super.key,
    required this.category,
    this.size = 38,
    this.radius = AppRadius.tile,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = colorByHex(category?.color ?? '#888780', palette.muted);

    return AnimatedScale(
      scale: selected ? 1.08 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: palette.tileBg(color),
          borderRadius: BorderRadius.circular(radius),
          border: selected ? Border.all(color: color, width: 2) : null,
        ),
        child: CategoryIcon(
          category?.icon ?? 'dots',
          size: size * 0.52,
          color: color,
        ),
      ),
    );
  }
}

/// 记一笔用的 4 列分类网格，对应视觉稿 .cat-grid。
///
/// FR-27：分类多时**只占两行高度**，第 3 行起在网格内部滚动，底部用
/// 渐隐提示「下面还有」。1～8 个分类时不出现滚动，高度收缩贴合内容，
/// 下方「备注」紧接其后。
///
/// 高度不写死像素，由实际可用宽度反推：不同屏宽、不同字号缩放下
/// 列宽变化，写死会让第二行文字被裁掉。
class CategoryGrid extends StatelessWidget {
  final List<CategoryRecord> categories;
  final String selectedId;
  final ValueChanged<String> onSelected;

  const CategoryGrid({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  static const double _mainSpacing = 10;
  static const double _crossSpacing = 4;
  static const double _aspectRatio = 0.82;

  /// 渐隐高度：26dp 会把第二行文字洗掉，14dp 是视觉稿实测值。
  static const double _fadeHeight = 14;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (categories.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth -
                _crossSpacing * (categoryGridColumns - 1)) /
            categoryGridColumns;
        final itemHeight = itemWidth / _aspectRatio;
        final totalRows = (categories.length / categoryGridColumns).ceil();
        final visibleRows = totalRows.clamp(1, categoryGridMaxRows);
        final height =
            itemHeight * visibleRows + _mainSpacing * (visibleRows - 1);
        final scrollable = totalRows > categoryGridMaxRows;

        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: GridView.builder(
                  padding: EdgeInsets.zero,
                  // 不可滚时把拖动透传给外层 ListView，避免页面「滚不动」；
                  // 可滚时用 Clamping，手指落在网格内就滚网格。
                  physics: scrollable
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: categoryGridColumns,
                    mainAxisSpacing: _mainSpacing,
                    crossAxisSpacing: _crossSpacing,
                    childAspectRatio: _aspectRatio,
                  ),
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final category = categories[index];
                    final selected = category.id == selectedId;
                    return InkWell(
                      onTap: () => onSelected(category.id),
                      borderRadius: BorderRadius.circular(10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CategoryTile(
                            category: category,
                            size: 32,
                            radius: AppRadius.tileSmall,
                            selected: selected,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: selected ? palette.ink : palette.muted,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (scrollable)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: _fadeHeight,
                  // 必须 IgnorePointer，否则会吞掉最后一行底部的点击。
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            palette.bg.withValues(alpha: 0),
                            palette.bg,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
