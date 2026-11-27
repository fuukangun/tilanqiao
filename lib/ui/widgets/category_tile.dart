import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../theme/app_theme.dart';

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
    final icon = iconByName(category?.icon ?? 'dots');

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
        child: Icon(icon, size: size * 0.52, color: color),
      ),
    );
  }
}

/// 记一笔用的 4 列分类网格，对应视觉稿 .cat-grid。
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

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 4,
        childAspectRatio: 0.82,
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
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
