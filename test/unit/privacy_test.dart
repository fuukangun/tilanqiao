import 'package:flutter_test/flutter_test.dart';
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
}
