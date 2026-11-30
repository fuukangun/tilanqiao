import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../theme/app_theme.dart';

/// 区块标题：左侧标题 + 右侧小字，对应视觉稿 .sec-title。
class SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;
  final Widget? trailingWidget;
  final EdgeInsetsGeometry padding;

  const SectionTitle(
    this.title, {
    super.key,
    this.trailing,
    this.trailingWidget,
    this.padding = const EdgeInsets.only(top: 18, bottom: 10),
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          if (trailingWidget != null)
            trailingWidget!
          else if (trailing != null)
            Text(trailing!,
                style: TextStyle(fontSize: 11, color: palette.muted)),
        ],
      ),
    );
  }
}

/// 三宫格指标，对应视觉稿 .metric-row。
class MetricRow extends StatelessWidget {
  final List<MetricCell> children;

  const MetricRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

class MetricCell extends StatelessWidget {
  final String label;
  final int cents;
  final Color? color;

  const MetricCell({
    super.key,
    required this.label,
    required this.cents,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: palette.muted)),
          const SizedBox(height: 5),
          Text(
            formatCompactCents(cents),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color ?? palette.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 弹层顶部的拖拽条，对应视觉稿 .sheet-bar。
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 34,
      height: 4,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color:
            palette.isDark ? const Color(0xFF3A465B) : const Color(0xFFDDE3EC),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

/// 弹层标题行，对应视觉稿 .sheet-head。
class SheetHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SheetHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 信息行：左标签右值，对应视觉稿 .field。
class InfoField extends StatelessWidget {
  final String label;
  final String value;
  final Widget? valueWidget;

  const InfoField({
    super.key,
    required this.label,
    required this.value,
    this.valueWidget,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
              color: palette.line.withValues(alpha: 0.7), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: palette.muted)),
          const SizedBox(width: 16),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget ??
                  Text(
                    value,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// App 图标，与桌面图标共用同一份图形（`assets/app_icon.png`）。
///
/// 图形自带 0.21 圆角、四角透明，所以这里不再用 ClipRRect 二次裁剪 ——
/// 否则圆角比例和启动器上看到的对不上。
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/app_icon.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
    );
  }
}

/// 备注输入行：左标签 + 右对齐输入 + 右侧字数提示。
///
/// 字数上限 [noteMaxLength] 是硬限制：备注会被拼进明细列表的标题行
/// （「餐饮 · 备注」），超长会把分类名和时间挤掉。
/// 传 [controller] 时由外部持有（详情页保存要用），否则内部自建。
class NoteField extends StatefulWidget {
  final TextEditingController? controller;

  /// 传了就用外部的焦点节点，页面据此判断「现在是不是在写备注」。
  final FocusNode? focusNode;
  final String initial;
  final ValueChanged<String>? onChanged;
  final double minHeight;

  const NoteField({
    super.key,
    this.controller,
    this.focusNode,
    this.initial = '',
    this.onChanged,
    this.minHeight = 40,
  });

  @override
  State<NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<NoteField> {
  late final bool _ownsController = widget.controller == null;
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController(text: widget.initial);

  @override
  void initState() {
    super.initState();
    // 只重建自己，不惊动外层页面
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final used = _controller.text.characters.length;
    return Container(
      constraints: BoxConstraints(minHeight: widget.minHeight),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
              color: palette.line.withValues(alpha: 0.7), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Text('备注', style: TextStyle(fontSize: 12, color: palette.muted)),
          const SizedBox(width: 16),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: widget.focusNode,
              textAlign: TextAlign.right,
              maxLength: noteMaxLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              // 备注只有一行，给输入法一个「完成」键：点完就收起键盘，
              // 焦点回到金额，数字键盘随之回来。
              textInputAction: TextInputAction.done,
              style: TextStyle(fontSize: 12, color: palette.ink),
              decoration: InputDecoration(
                counterText: '',
                isDense: true,
                border: InputBorder.none,
                hintText: '选填',
                hintStyle: TextStyle(fontSize: 12, color: palette.muted),
              ),
              onChanged: widget.onChanged,
            ),
          ),
          // 固定宽度占位，字数变化时输入框不会跳动
          SizedBox(
            width: 32,
            child: Text(
              '$used/$noteMaxLength',
              textAlign: TextAlign.right,
              // 写满时变主题色，提示「到此为止了」
              style: TextStyle(
                fontSize: 10,
                color: used >= noteMaxLength ? AppColors.brand : palette.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 自定义数字键盘，对应视觉稿 .keypad。
class Keypad extends StatelessWidget {
  final ValueChanged<String> onKey;

  const Keypad({super.key, required this.onKey});

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', 'back'],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Expanded(
                    child: _KeyButton(
                      value: row[i],
                      palette: palette,
                      onTap: () => onKey(row[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  final String value;
  final AppPalette palette;
  final VoidCallback onTap;

  const _KeyButton(
      {required this.value, required this.palette, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.isDark ? const Color(0xFF232D3C) : const Color(0xFFF6F8FB),
      borderRadius: BorderRadius.circular(AppRadius.tileSmall),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.tileSmall),
        child: SizedBox(
          height: 38,
          child: Center(
            child: value == 'back'
                ? Icon(Icons.backspace_outlined, size: 17, color: palette.ink)
                : Text(
                    value,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// 空状态：图标 + 文案 + 可选引导按钮。
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    this.icon = Icons.receipt_long_outlined,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon,
                  size: 28, color: palette.muted.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.muted, height: 1.6),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(140, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 页面顶部标题行（非 AppBar 场景），对应视觉稿 .screen-head。
class ScreenHead extends StatelessWidget {
  final Widget title;
  final Widget? leading;
  final Widget? trailing;

  const ScreenHead({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(child: title),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 方形图标按钮，对应视觉稿 .icon-btn。
class SquareIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? semanticLabel;

  const SquareIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 32,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      label: semanticLabel,
      button: true,
      child: Material(
        color:
            palette.isDark ? const Color(0xFF232D3C) : const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon,
                size: 17,
                color:
                    palette.isDark ? palette.muted : const Color(0xFF66738A)),
          ),
        ),
      ),
    );
  }
}
