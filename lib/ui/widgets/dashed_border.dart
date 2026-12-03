import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 虚线圆角边框，对应视觉稿 `.budget-empty` 的 dashed 描边。
///
/// Flutter 没有内置虚线边框，用 [PathMetrics] 把圆角矩形路径切成短段绘制。
class DashedRoundedBox extends StatelessWidget {
  final Widget child;
  final Color color;
  final Color? background;
  final double radius;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;

  const DashedRoundedBox({
    super.key,
    required this.child,
    required this.color,
    this.background,
    this.radius = 16,
    this.strokeWidth = 1,
    this.dashWidth = 4,
    this.dashSpace = 3,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(
        color: color,
        background: background,
        radius: radius,
        strokeWidth: strokeWidth,
        dashWidth: dashWidth,
        dashSpace: dashSpace,
      ),
      child: child,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final Color? background;
  final double radius;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;

  _DashedBorderPainter({
    required this.color,
    required this.background,
    required this.radius,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashSpace,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );

    if (background != null) {
      canvas.drawRRect(rrect, Paint()..color = background!);
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final path = Path()..addRRect(rrect);
    final step = math.max(0.1, dashWidth + dashSpace);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += step;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.background != background ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.dashWidth != dashWidth ||
      old.dashSpace != dashSpace;
}
