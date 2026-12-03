import 'package:flutter/material.dart';

import '../../core/constants.dart';
import 'app_shell.dart';

/// 统一的应用内轻提示入口。
///
/// 底部导航是叠在 body 上的浮层，`Scaffold` 不知道它占了 [bottomBarHeight]，
/// 所以默认贴底的提示会正好压在导航上，并且在消失前吞掉导航的点击。
/// 这里做两件事：
///
/// 1. `behavior: floating` —— 只有浮动模式才认 `margin`（fixed 会忽略），
///    且提示只在自己的矩形内吃点击，不会覆盖整条导航；
/// 2. 底距按 [BottomBarInset] 动态抬高到导航之上，无导航的页面仍贴底 16dp。
///
/// 新增提示一律走这里，不要再直接调 `ScaffoldMessenger.showSnackBar`。
void showAppSnack(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  final barHeight = BottomBarInset.maybeOf(context);
  final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
  final bottom = barHeight == null
      ? snackGapDefault + safeBottom
      : barHeight + snackGapAboveBar + safeBottom;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        action: action,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(14, 0, 14, bottom),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        backgroundColor: const Color(0xFF18212F),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: duration,
      ),
    );
}
