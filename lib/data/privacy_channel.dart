import 'dart:io';

import 'package:flutter/services.dart';

import '../core/constants.dart';

/// 指纹验证结果。原生只回传结果，不暴露系统错误码细节。
enum BiometricResult { success, canceled, failed, lockout, unavailable }

/// 安卓原生隐私能力的薄封装：FLAG_SECURE、后台遮挡与 BiometricPrompt。
class PrivacyChannel {
  const PrivacyChannel();

  static const MethodChannel _channel = MethodChannel(privacyChannelName);

  Future<void> setSecure(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setSecure', {'enabled': enabled});
    } on PlatformException {
      // 原生能力不可用时不影响 Dart 侧状态，避免开关无法保存。
    } on MissingPluginException {
      // 单元测试或非安卓环境。
    }
  }

  Future<void> hideCover() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('hideCover');
    } on PlatformException {
      // 忽略：遮挡层不存在时无需处理。
    } on MissingPluginException {
      // 单元测试或非安卓环境。
    }
  }

  Future<bool> canAuthenticate() async {
    if (!Platform.isAndroid) return false;
    try {
      final status = await _channel.invokeMethod<int>('canAuthenticate');
      // BiometricManager.BIOMETRIC_SUCCESS == 0
      return status == 0;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<BiometricResult> authenticate(String purpose) async {
    if (!Platform.isAndroid) return BiometricResult.unavailable;
    try {
      final ok = await _channel
          .invokeMethod<bool>('authenticate', {'purpose': purpose});
      return ok == true ? BiometricResult.success : BiometricResult.failed;
    } on PlatformException catch (error) {
      return switch (error.code) {
        'BIOMETRIC_CANCELED' => BiometricResult.canceled,
        'BIOMETRIC_LOCKOUT' => BiometricResult.lockout,
        'BIOMETRIC_UNAVAILABLE' => BiometricResult.unavailable,
        _ => BiometricResult.failed,
      };
    } on MissingPluginException {
      return BiometricResult.unavailable;
    }
  }
}
