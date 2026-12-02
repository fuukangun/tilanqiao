import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/data/privacy_repository.dart';
import 'package:tilanqiao/state/privacy_providers.dart';

void main() {
  group('隐私密码', () {
    const salt = 'MDEyMzQ1Njc4OWFiY2RlZg==';

    test('PBKDF2-HMAC-SHA256 与 Python hashlib 结果一致', () {
      final hash = derivePrivacyPinHash('123456', salt, 10);
      expect(hash, 'xvR/8UxUX1vqAWYu0vWXv6QF/PRPgkn4RRo6Sk15M5E=');
    });

    test('同一密码不同盐产生不同哈希', () {
      final a = derivePrivacyPinHash('123456', salt, 10);
      final b = derivePrivacyPinHash(
        '123456',
        'YWJjZGVmZ2hpamtsbW5vcA==',
        10,
      );
      expect(a, isNot(b));
    });

    test('拒绝不足 6 位与全相同数字', () {
      expect(isWeakPin('12345'), isTrue);
      expect(isWeakPin('000000'), isTrue);
      expect(isWeakPin('111111'), isTrue);
      expect(isWeakPin('123456'), isFalse);
    });

    test('常量时间比较只接受完全一致的字符串', () {
      expect(constantTimeEquals('abc', 'abc'), isTrue);
      expect(constantTimeEquals('abc', 'abd'), isFalse);
      expect(constantTimeEquals('abc', 'abcd'), isFalse);
    });
  });

  group('宽限期', () {
    test('只接受 0 / 30 / 60 / 180 / 300 秒', () {
      expect(normalizeGrace(0), 0);
      expect(normalizeGrace(30), 30);
      expect(normalizeGrace(60), 60);
      expect(normalizeGrace(180), 180);
      expect(normalizeGrace(300), 300);
      expect(normalizeGrace(-5), 0);
      expect(normalizeGrace(301), 300);
    });

    test('停留时长小于宽限期不锁定，达到宽限期锁定', () {
      final now = DateTime(2026, 12, 2, 20, 0, 0);
      expect(
        shouldLockAfterBackground(
          leftAt: now.subtract(const Duration(seconds: 29)),
          now: now,
          graceSeconds: 30,
        ),
        isFalse,
      );
      expect(
        shouldLockAfterBackground(
          leftAt: now.subtract(const Duration(seconds: 30)),
          now: now,
          graceSeconds: 30,
        ),
        isTrue,
      );
    });

    test('冷启动与「立即」宽限期都需要锁定', () {
      final now = DateTime(2026, 12, 2, 20, 0, 0);
      expect(
        shouldLockAfterBackground(
          leftAt: null,
          now: now,
          graceSeconds: 300,
        ),
        isTrue,
      );
      expect(
        shouldLockAfterBackground(
          leftAt: now.subtract(const Duration(seconds: 1)),
          now: now,
          graceSeconds: 0,
        ),
        isTrue,
      );
    });
  });

  group('解锁方式', () {
    test('非法或缺失取值回落到密码优先', () {
      expect(normalizeUnlockMethod(null), unlockMethodPin);
      expect(normalizeUnlockMethod(''), unlockMethodPin);
      expect(normalizeUnlockMethod('face'), unlockMethodPin);
      expect(normalizeUnlockMethod('biometric'), unlockMethodBiometric);
      expect(normalizeUnlockMethod('pin'), unlockMethodPin);
    });

    test('状态默认密码优先，指纹优先时标记 biometricFirst', () {
      final base = PrivacyState.fromSnapshot(PrivacySnapshot.empty());
      expect(base.biometricFirst, isFalse);
      expect(base.copyWith(unlockMethod: unlockMethodBiometric).biometricFirst,
          isTrue);
    });

    test('指纹不可用时拒绝切到指纹优先', () async {
      final controller = PrivacyController(
        _StubRepository(),
        PrivacySnapshot.empty(),
      );
      expect(
        await controller.setUnlockMethod(unlockMethodBiometric),
        isFalse,
      );
      expect(controller.state.unlockMethod, unlockMethodPin);
    });

    test('指纹可用时可切到指纹优先并持久化', () async {
      final repository = _StubRepository();
      final controller = PrivacyController(repository, PrivacySnapshot.empty());
      await controller.loadBiometricAvailability();
      expect(controller.state.biometricAvailable, isTrue);

      expect(await controller.setUnlockMethod(unlockMethodBiometric), isTrue);
      expect(controller.state.unlockMethod, unlockMethodBiometric);
      expect(repository.savedMethod, unlockMethodBiometric);
    });
  });
}

class _StubRepository extends PrivacyRepository {
  String? savedMethod;

  @override
  Future<void> setUnlockMethod(String method) async => savedMethod = method;

  @override
  Future<bool> canAuthenticate() async => true;
}
