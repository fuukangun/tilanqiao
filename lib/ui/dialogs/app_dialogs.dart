import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 通用确认弹窗，对应视觉稿 .dialog（宽 246、圆角 18、图标 + 标题 + 说明 + 双按钮）。
Future<bool> showConfirmDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = '取消',
  bool danger = true,
}) async {
  final palette = AppPalette.of(context);
  final result = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0x57121823),
    builder: (context) => _DialogShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DialogIcon(icon: icon, danger: danger, palette: palette),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style:
                TextStyle(fontSize: 11.5, color: palette.muted, height: 1.65),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _DialogButton(
                  label: cancelLabel,
                  palette: palette,
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _DialogButton(
                  label: confirmLabel,
                  palette: palette,
                  filled: danger ? palette.exp : AppColors.brand,
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// P13 删除流水确认。
Future<bool> showDeleteTransactionDialog(BuildContext context) {
  return showConfirmDialog(
    context,
    icon: Icons.priority_high_rounded,
    title: '删除这笔流水？',
    message: '删除后将从列表和报表中移除，可通过备份文件恢复。',
    confirmLabel: '删除',
  );
}

/// P14 清空全部数据：必须输入「清空」才可确认，并提供导出备份入口。
Future<bool> showClearDataDialog(
  BuildContext context, {
  VoidCallback? onExportFirst,
}) async {
  final result = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0x57121823),
    builder: (context) => _ClearDataDialog(onExportFirst: onExportFirst),
  );
  return result ?? false;
}

class _ClearDataDialog extends StatefulWidget {
  final VoidCallback? onExportFirst;

  const _ClearDataDialog({this.onExportFirst});

  @override
  State<_ClearDataDialog> createState() => _ClearDataDialogState();
}

class _ClearDataDialogState extends State<_ClearDataDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _confirmed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return _DialogShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DialogIcon(
              icon: Icons.priority_high_rounded,
              danger: true,
              palette: palette),
          const SizedBox(height: 10),
          Text(
            '清空全部数据',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '此操作不可撤销。建议先导出备份。',
            textAlign: TextAlign.center,
            style:
                TextStyle(fontSize: 11.5, color: palette.muted, height: 1.65),
          ),
          const SizedBox(height: 12),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: TextField(
                controller: _controller,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: palette.ink),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: '输入「清空」确认',
                  hintStyle: TextStyle(fontSize: 12, color: palette.muted),
                ),
                onChanged: (value) {
                  final next = value.trim() == '清空';
                  if (next != _confirmed) setState(() => _confirmed = next);
                },
              ),
            ),
          ),
          if (widget.onExportFirst != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop(false);
                widget.onExportFirst!();
              },
              child: Text(
                '先导出备份 ›',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.brand,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DialogButton(
                  label: '取消',
                  palette: palette,
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _DialogButton(
                  label: '确认清空',
                  palette: palette,
                  filled: _confirmed ? palette.exp : null,
                  disabled: !_confirmed,
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogShell extends StatelessWidget {
  final Widget child;

  const _DialogShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: 246,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppPalette.of(context).card,
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF18212F).withValues(alpha: 0.18),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

class _DialogIcon extends StatelessWidget {
  final IconData icon;
  final bool danger;
  final AppPalette palette;

  const _DialogIcon(
      {required this.icon, required this.danger, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: danger ? palette.expBg : palette.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child:
          Icon(icon, size: 20, color: danger ? palette.exp : AppColors.brand),
    );
  }
}

class _DialogButton extends StatelessWidget {
  final String label;
  final AppPalette palette;
  final Color? filled;
  final bool disabled;
  final VoidCallback onTap;

  const _DialogButton({
    required this.label,
    required this.palette,
    required this.onTap,
    this.filled,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final background = disabled
        ? (palette.isDark ? const Color(0xFF3A2224) : AppColors.ghostLine)
        : (filled ?? palette.card);
    final foreground = filled == null
        ? palette.ink
        : (disabled ? Colors.white.withValues(alpha: 0.85) : Colors.white);

    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          border: filled == null
              ? Border.all(color: palette.line, width: 0.5)
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: filled == null ? FontWeight.w400 : FontWeight.w600,
            color: filled == null ? palette.ink : foreground,
          ),
        ),
      ),
    );
  }
}
