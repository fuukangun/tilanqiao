import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 6 位密码圆点指示。
class PinDots extends StatelessWidget {
  final int filled;
  final bool error;
  final int length;

  const PinDots({
    super.key,
    required this.filled,
    this.error = false,
    this.length = 6,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final active = error ? palette.exp : AppColors.brand;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 5.5),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: i < filled ? active : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: i < filled ? active : palette.line,
                width: 1.5,
              ),
            ),
          ),
      ],
    );
  }
}

/// 纯数字键盘：1–9、空位、0、退格。用于解锁与密码设置。
class PinKeypad extends StatelessWidget {
  final ValueChanged<String> onKey;
  final bool enabled;

  const PinKeypad({
    super.key,
    required this.onKey,
    this.enabled = true,
  });

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['', '0', 'back'],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: row[i].isEmpty
                        ? const SizedBox(height: 44)
                        : _PinKey(
                            value: row[i],
                            palette: palette,
                            enabled: enabled,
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

class _PinKey extends StatelessWidget {
  final String value;
  final AppPalette palette;
  final bool enabled;
  final VoidCallback onTap;

  const _PinKey({
    required this.value,
    required this.palette,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.isDark ? const Color(0xFF232D3C) : const Color(0xFFF6F8FB),
      borderRadius: BorderRadius.circular(AppRadius.tileSmall),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.tileSmall),
        child: SizedBox(
          height: 44,
          child: Center(
            child: value == 'back'
                ? Icon(
                    Icons.backspace_outlined,
                    size: 18,
                    color: enabled ? palette.ink : palette.muted,
                  )
                : Text(
                    value,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: enabled ? palette.ink : palette.muted,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
