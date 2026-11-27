import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'datetime_sheet.dart';

/// P04 筛选面板：类型单选、分类多选、日期范围、关键词，实时显示结果数。
Future<FilterState?> showFilterSheet(
  BuildContext context, {
  required FilterState initial,
}) {
  return showModalBottomSheet<FilterState>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _FilterSheet(initial: initial),
  );
}

class _FilterSheet extends ConsumerStatefulWidget {
  final FilterState initial;

  const _FilterSheet({required this.initial});

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late FilterState _draft = widget.initial;
  late final TextEditingController _keywordController =
      TextEditingController(text: widget.initial.keyword);

  Timer? _debounce;
  int? _count;
  bool _counting = false;

  @override
  void initState() {
    super.initState();
    _refreshCount();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _keywordController.dispose();
    super.dispose();
  }

  void _scheduleCount() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _refreshCount);
  }

  Future<void> _refreshCount() async {
    if (!mounted) return;
    setState(() => _counting = true);
    final list = await ref.read(repositoryProvider).transactions(
          type: _draft.type.isEmpty ? null : _draft.type,
          categoryIds: _draft.categoryIds.isEmpty ? null : _draft.categoryIds,
          fromIso: _draft.from == null ? null : toIsoWithOffset(_draft.from!),
          toIso: _draft.to == null
              ? null
              : toIsoWithOffset(DateTime(_draft.to!.year, _draft.to!.month,
                  _draft.to!.day, 23, 59, 59)),
          keyword: _draft.keyword.isEmpty ? null : _draft.keyword,
        );
    if (!mounted) return;
    setState(() {
      _count = list.length;
      _counting = false;
    });
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final start = await showDateTimeSheet(
      context,
      initial: _draft.from ?? DateTime(now.year, now.month),
      title: '选择开始日期',
      dateOnly: true,
    );
    if (start == null || !mounted) return;
    final end = await showDateTimeSheet(
      context,
      initial: _draft.to ?? now,
      title: '选择结束日期',
      dateOnly: true,
    );
    if (end == null || !mounted) return;
    final from = DateTime(start.year, start.month, start.day);
    final to = DateTime(end.year, end.month, end.day);
    setState(() {
      _draft = _draft.copyWith(
        from: from.isAfter(to) ? to : from,
        to: from.isAfter(to) ? from : to,
      );
    });
    _refreshCount();
  }

  void _applyPreset(int days) {
    final now = DateTime.now();
    setState(() {
      _draft = _draft.copyWith(
        from: days == 0
            ? DateTime(now.year, now.month)
            : now.subtract(Duration(days: days)),
        to: now,
      );
    });
    _refreshCount();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final allCategories =
        ref.watch(categoriesProvider).asData?.value ?? <CategoryRecord>[];
    // 分类随类型联动：选了支出就只显示支出分类。
    final categories = _draft.type.isEmpty
        ? allCategories
        : allCategories.where((item) => item.type == _draft.type).toList();

    final rangeLabel = _draft.from == null || _draft.to == null
        ? null
        : '${_draft.from!.month}月${_draft.from!.day}日 – ${_draft.to!.month}月${_draft.to!.day}日';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            SheetHeader(
              title: '筛选流水',
              trailing: TextButton(
                onPressed: () {
                  setState(() {
                    _draft = const FilterState();
                    _keywordController.clear();
                  });
                  _refreshCount();
                },
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: palette.muted,
                ),
                child: const Text('重置'),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  _Label('类型', palette: palette),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in const [
                        ['', '全部'],
                        [typeExpense, '支出'],
                        [typeIncome, '收入'],
                      ])
                        _Chip(
                          label: entry[1],
                          selected: _draft.type == entry[0],
                          palette: palette,
                          onTap: () {
                            final allowed = allCategories
                                .where((item) =>
                                    entry[0].isEmpty || item.type == entry[0])
                                .map((item) => item.id)
                                .toSet();
                            setState(() {
                              _draft = _draft.copyWith(
                                type: entry[0],
                                categoryIds: _draft.categoryIds
                                    .where(allowed.contains)
                                    .toList(),
                              );
                            });
                            _refreshCount();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Label('分类（可多选）', palette: palette),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final category in categories)
                        _Chip(
                          label: category.name,
                          selected: _draft.categoryIds.contains(category.id),
                          palette: palette,
                          onTap: () {
                            final ids = List<String>.from(_draft.categoryIds);
                            if (ids.contains(category.id)) {
                              ids.remove(category.id);
                            } else {
                              ids.add(category.id);
                            }
                            setState(() =>
                                _draft = _draft.copyWith(categoryIds: ids));
                            _refreshCount();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Label('日期范围', palette: palette),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip(
                        label: '近30天',
                        selected: _isPreset(30),
                        palette: palette,
                        onTap: () => _applyPreset(30),
                      ),
                      _Chip(
                        label: '本月',
                        selected: _isPreset(0),
                        palette: palette,
                        onTap: () => _applyPreset(0),
                      ),
                      _Chip(
                        label: rangeLabel ?? '自定义',
                        selected: rangeLabel != null,
                        palette: palette,
                        onTap: _pickRange,
                      ),
                      if (_draft.from != null)
                        _Chip(
                          label: '清除日期',
                          selected: false,
                          palette: palette,
                          onTap: () {
                            setState(() =>
                                _draft = _draft.copyWith(clearDates: true));
                            _refreshCount();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Label('关键词', palette: palette),
                  TextField(
                    controller: _keywordController,
                    style: TextStyle(fontSize: 13, color: palette.ink),
                    decoration: InputDecoration(
                      hintText: '匹配备注或分类名',
                      hintStyle: TextStyle(fontSize: 13, color: palette.muted),
                    ),
                    onChanged: (value) {
                      _draft = _draft.copyWith(keyword: value);
                      _scheduleCount();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_draft),
                    child: Text(
                      _counting || _count == null ? '查看结果' : '查看 $_count 条结果',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool _isPreset(int days) {
    if (_draft.from == null || _draft.to == null) return false;
    final now = DateTime.now();
    final expectedFrom = days == 0
        ? DateTime(now.year, now.month)
        : now.subtract(Duration(days: days));
    return _draft.from!.year == expectedFrom.year &&
        _draft.from!.month == expectedFrom.month &&
        _draft.from!.day == expectedFrom.day;
  }
}

class _Label extends StatelessWidget {
  final String text;
  final AppPalette palette;

  const _Label(this.text, {required this.palette});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(fontSize: 12, color: palette.muted),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.brandSoft : palette.card,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          border: Border.all(
            color: selected
                ? AppColors.brand.withValues(alpha: 0.5)
                : palette.line,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: selected ? AppColors.brand : palette.muted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
