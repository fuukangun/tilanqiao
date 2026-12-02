import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import 'database.dart';
import 'privacy_channel.dart';

/// 冷启动时需要一次性读取的隐私配置。
class PrivacySnapshot {
  final bool enabled;
  final bool hasPin;
  final int graceSeconds;
  final String unlockMethod;

  const PrivacySnapshot({
    required this.enabled,
    required this.hasPin,
    required this.graceSeconds,
    this.unlockMethod = privacyDefaultUnlockMethod,
  });

  factory PrivacySnapshot.empty() => const PrivacySnapshot(
        enabled: false,
        hasPin: false,
        graceSeconds: privacyDefaultGraceSeconds,
      );
}

/// 隐私模式的本地凭据与开关仓储。
///
/// 密码只保存 PBKDF2 派生的盐与哈希，不保存明文，也不写入备份 settings。
class PrivacyRepository {
  PrivacyRepository({
    AppDatabase? database,
    PrivacyChannel channel = const PrivacyChannel(),
  })  : _db = database ?? AppDatabase.instance,
        _channel = channel;

  final AppDatabase _db;
  final PrivacyChannel _channel;

  static const int defaultIterations = 100000;

  Future<PrivacySnapshot> load() async {
    final enabled = await _db.getMeta(privacyEnabledKey) == '1';
    final salt = await _db.getMeta(privacyPinSaltKey);
    final hash = await _db.getMeta(privacyPinHashKey);
    final grace = int.tryParse(
          await _db.getMeta(privacyGraceKey) ?? '',
        ) ??
        privacyDefaultGraceSeconds;
    return PrivacySnapshot(
      enabled: enabled,
      hasPin: (salt?.isNotEmpty ?? false) && (hash?.isNotEmpty ?? false),
      graceSeconds: normalizeGrace(grace),
      unlockMethod: normalizeUnlockMethod(
        await _db.getMeta(privacyUnlockMethodKey),
      ),
    );
  }

  Future<bool> isEnabled() async => await _db.getMeta(privacyEnabledKey) == '1';

  Future<void> setEnabled(bool enabled) async {
    await _db.setMeta(privacyEnabledKey, enabled ? '1' : '0');
    await _channel.setSecure(enabled);
  }

  Future<int> getGraceSeconds() async {
    final value = int.tryParse(
      await _db.getMeta(privacyGraceKey) ?? '',
    );
    return normalizeGrace(value ?? privacyDefaultGraceSeconds);
  }

  Future<void> setGraceSeconds(int seconds) async {
    await _db.setMeta(privacyGraceKey, normalizeGrace(seconds).toString());
  }

  /// 默认解锁方式：`pin` 或 `biometric`。
  Future<String> getUnlockMethod() async {
    return normalizeUnlockMethod(await _db.getMeta(privacyUnlockMethodKey));
  }

  Future<void> setUnlockMethod(String method) async {
    await _db.setMeta(privacyUnlockMethodKey, normalizeUnlockMethod(method));
  }

  Future<bool> hasPin() async {
    final salt = await _db.getMeta(privacyPinSaltKey);
    final hash = await _db.getMeta(privacyPinHashKey);
    return (salt?.isNotEmpty ?? false) && (hash?.isNotEmpty ?? false);
  }

  /// 设置或重置密码：新盐 + 新哈希在同一事务内覆盖，避免只写一半。
  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => random.nextInt(256));
    final salt = base64Encode(saltBytes);
    final iterations =
        int.tryParse(await _db.getMeta(privacyPinIterationsKey) ?? '') ??
            defaultIterations;
    final hash = await compute(_derivePinHash, <String, Object?>{
      'pin': pin,
      'salt': salt,
      'iterations': iterations,
    });

    await _db.db.transaction((txn) async {
      await txn.insert(
        'app_meta',
        {'key': privacyPinSaltKey, 'value': salt},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'app_meta',
        {'key': privacyPinHashKey, 'value': hash},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'app_meta',
        {'key': privacyPinIterationsKey, 'value': iterations.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _db.getMeta(privacyPinSaltKey);
    final storedHash = await _db.getMeta(privacyPinHashKey);
    final iterations =
        int.tryParse(await _db.getMeta(privacyPinIterationsKey) ?? '') ??
            defaultIterations;
    if (salt == null || storedHash == null) return false;

    final hash = await compute(_derivePinHash, <String, Object?>{
      'pin': pin,
      'salt': salt,
      'iterations': iterations,
    });
    return constantTimeEquals(hash, storedHash);
  }

  Future<void> hideCover() => _channel.hideCover();

  Future<bool> canAuthenticate() => _channel.canAuthenticate();

  Future<BiometricResult> authenticate(String purpose) =>
      _channel.authenticate(purpose);
}

int normalizeGrace(int seconds) {
  if (privacyGraceOptions.contains(seconds)) return seconds;
  if (seconds <= 0) return 0;
  return privacyMaxGraceSeconds;
}

/// 非法或缺失的取值一律回落到密码优先，避免脏数据把用户挡在门外。
String normalizeUnlockMethod(String? method) {
  if (method == unlockMethodBiometric) return unlockMethodBiometric;
  return privacyDefaultUnlockMethod;
}

/// 供测试与 UI 复用：两次密码是否一致、是否为全相同数字。
bool isWeakPin(String pin) {
  if (pin.length != 6) return true;
  return pin.split('').every((char) => char == pin[0]);
}

bool constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

/// 顶层函数，供 [compute] 在后台 isolate 执行 PBKDF2。
String _derivePinHash(Map<String, Object?> input) {
  final pin = input['pin'] as String;
  final salt = base64Decode(input['salt'] as String);
  final iterations = input['iterations'] as int;
  const keyLength = 32;
  const hashLength = 32;

  final hmac = Hmac(sha256, utf8.encode(pin));
  final blocks = (keyLength / hashLength).ceil();
  final output = <int>[];

  for (var block = 1; block <= blocks; block++) {
    final blockInput = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt);
    blockInput[salt.length] = (block >> 24) & 0xff;
    blockInput[salt.length + 1] = (block >> 16) & 0xff;
    blockInput[salt.length + 2] = (block >> 8) & 0xff;
    blockInput[salt.length + 3] = block & 0xff;

    var u = hmac.convert(blockInput).bytes;
    final t = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    output.addAll(t);
  }

  return base64Encode(output.sublist(0, keyLength));
}

/// 仅测试使用：用指定迭代次数派生，避免单测等待 10 万次。
@visibleForTesting
String derivePrivacyPinHash(String pin, String salt, int iterations) {
  return _derivePinHash(<String, Object?>{
    'pin': pin,
    'salt': salt,
    'iterations': iterations,
  });
}
