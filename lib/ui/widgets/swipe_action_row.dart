import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 左滑露出「编辑 / 删除」的操作行。
class SwipeActionRow extends StatefulWidget {
  final Widget child;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const SwipeActionRow({
    super.key,
    required this.child,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<SwipeActionRow> createState() => _SwipeActionRowState();
}

class _SwipeActionRowState extends State<SwipeActionRow> {
  static const double _actionWidth = 74;
  static const double _maxOffset = -(_actionWidth * 2);

  double _offset = 0;

  void _close() => setState(() => _offset = 0);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ActionButton(
                  width: _actionWidth,
                  label: '编辑',
                  color: AppColors.brand,
                  onTap: () {
                    _close();
                    widget.onEdit();
                  },
                ),
                _ActionButton(
                  width: _actionWidth,
                  label: '删除',
                  color: palette.exp,
                  onTap: () {
                    _close();
                    widget.onDelete();
                  },
                ),
              ],
            ),
          ),
          GestureDetector(
            onHorizontalDragUpdate: (details) {
              setState(() {
                _offset = (_offset + details.delta.dx).clamp(_maxOffset, 0.0);
              });
            },
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              setState(() {
                if (velocity < -200 ||
                    (_offset < _maxOffset / 2 && velocity >= 0)) {
                  _offset = _maxOffset;
                } else {
                  _offset = 0;
                }
              });
            },
            child: Transform.translate(
              offset: Offset(_offset, 0),
              child: Material(
                color: palette.bg,
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final double width;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.width,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        color: color,
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
