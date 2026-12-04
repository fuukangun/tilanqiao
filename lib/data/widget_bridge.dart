import 'dart:io';

import 'package:flutter/services.dart';

import '../core/constants.dart';
import 'widget_snapshot.dart';

/// 桌面小组件原生能力的薄封装。
///
/// 与 [PrivacyChannel] 同一套约定：**任何异常都吞掉**——
/// 桌面显示异常绝不能影响记账本身。
class WidgetBridge {
  const WidgetBridge();

  static const MethodChannel _channel = MethodChannel(widgetChannelName);

  /// 把快照推给原生。原生负责写入 SharedPreferences 并广播刷新。
  ///
  /// 返回 `true` 表示至少有一个小组件实例被刷新；
  /// 未添加小组件时返回 `false`（不是错误，只是没人在听）。
  Future<bool> push(WidgetSnapshot snapshot) async {
    if (!Platform.isAndroid) return false;
    try {
      final refreshed = await _channel.invokeMethod<bool>(
        'push',
        snapshot.toMap(),
      );
      return refreshed ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // 单元测试或非安卓环境。
      return false;
    }
  }

  /// 当前桌面上的小组件实例数，用于设置页显示「已添加 1 个」。
  Future<int> count() async {
    if (!Platform.isAndroid) return 0;
    try {
      final n = await _channel.invokeMethod<int>('count');
      return n ?? 0;
    } on PlatformException {
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// 请求系统「固定小组件」流程（API 26+）。
  ///
  /// 返回 `false` 表示系统不支持或被用户取消，调用方应回退到图文引导。
  Future<bool> requestPin() async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('requestPin');
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
