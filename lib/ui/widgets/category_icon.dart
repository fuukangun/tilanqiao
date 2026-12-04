import 'package:flutter/material.dart';

import '../../core/constants.dart';

/// 需要自绘的分类图标。
///
/// Material Icons 里没有「红包」和「咖啡豆」这两个图形：
/// - 红包只能拿信封近似，读起来是「邮件」；
/// - 咖啡豆只能拿咖啡杯顶替，根本不是豆子。
///
/// 这两枚改为按 24×24 网格自绘，线宽、圆角、描边收口与 Material 线性图标对齐，
/// 所以能和其他图标混排而不突兀。
const Set<String> customDrawnCategoryIcons = {'redpacket', 'coffee'};

/// 分类图标。绝大多数走 Material Icons，红包与咖啡豆走自绘。
///
/// 用法与 [Icon] 一致：给 [size] 与 [color]，由本组件负责居中。
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(
    this.name, {
    super.key,
    required this.size,
    required this.color,
  });

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!customDrawnCategoryIcons.contains(name)) {
      return Icon(iconByName(name), size: size, color: color);
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _CategoryGlyphPainter(
          name: name,
          color: color,
          size: size,
        ),
      ),
    );
  }
}

/// 在 24×24 网格里画图形，再整体缩放到目标尺寸并居中。
///
/// 居中这件事必须在 painter 里做：父级可能给紧约束（分类块 38×38 直接塞进来），
/// 此时 SizedBox 会被撑满，只能靠 translate 把 24 网格摆到正中。
class _CategoryGlyphPainter extends CustomPainter {
  _CategoryGlyphPainter({
    required this.name,
    required this.color,
    required this.size,
  });

  final String name;
  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final scale = size / 24;
    canvas.save();
    canvas.translate(
      (canvasSize.width - size) / 2,
      (canvasSize.height - size) / 2,
    );
    canvas.scale(scale);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (name == 'redpacket') {
      _paintRedPacket(canvas, stroke);
    } else {
      _paintCoffeeBean(canvas, stroke);
    }

    canvas.restore();
  }

  /// 红包：窄长比例（11×19，接近真实红包 1:1.7）+ 下弯封口 + 圆印。
  ///
  /// 比例是这枚图标的关键。第一版画成 15×17 的方盒，缩小后像购物袋；
  /// 改窄之后轮廓才读得出是「封」。
  void _paintRedPacket(Canvas canvas, Paint stroke) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.6, 2.4, 10.8, 19.2),
        const Radius.circular(2.2),
      ),
      stroke,
    );
    // 封口：从两侧向中间下弯，弧度刻意压扁，避免抢圆印的位置
    canvas.drawPath(
      Path()
        ..moveTo(6.6, 7.4)
        ..cubicTo(9.4, 11.2, 14.6, 11.2, 17.4, 7.4),
      stroke,
    );
    // 圆印：压在封口谷底，这是红包区别于普通信封的记号
    canvas.drawCircle(const Offset(12, 9.6), 2.2, stroke);
  }

  /// 咖啡豆：倾斜 -35° 的椭圆 + S 形褶皱。
  ///
  /// 褶皱用一条三次贝塞尔画成 S，控制点向两侧外推；
  /// 两端各留 1 个单位不贴边，缩小后才不会和豆子轮廓糊在一起。
  void _paintCoffeeBean(Canvas canvas, Paint stroke) {
    canvas.save();
    canvas.translate(12, 12);
    canvas.rotate(-0.62);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 12.4, height: 17.2),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -7.6)
        ..cubicTo(3.2, -4.6, -3.2, 4.6, 0, 7.6),
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CategoryGlyphPainter old) =>
      old.name != name || old.color != color || old.size != size;
}
