import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/privacy_channel.dart';
import '../data/privacy_repository.dart';

/// 隐私模式的持久配置 + 仅内存的运行时状态。
class PrivacyState {
  final bool enabled;
  final bool hasPin;
  final int graceSeconds;
  final String unlockMethod;
  final bool unlocked;
  final int failedAttempts;
  final DateTime? cooldownUntil;
  final DateTime? backgroundAt;
  final bool authInProgress;
  final bool biometricAvailable;
  final bool skipNextResume;

  const PrivacyState({
    required this.enabled,
    required this.hasPin,
    required this.graceSeconds,
    this.unlockMethod = privacyDefaultUnlockMethod,
    required this.unlocked,
    this.failedAttempts = 0,
    this.cooldownUntil,
    this.backgroundAt,
    this.authInProgress = false,
    this.biometricAvailable = false,
    this.skipNextResume = false,
  });

  bool get locked => enabled && !unlocked;

  /// 进入解锁页时是否直接唤起系统指纹。指纹不可用或处于冷却时仍回落到密码。
  bool get biometricFirst => unlockMethod == unlockMethodBiometric;

  factory PrivacyState.fromSnapshot(PrivacySnapshot snapshot) {
    return PrivacyState(
      enabled: snapshot.enabled,
      hasPin: snapshot.hasPin,
      graceSeconds: snapshot.graceSeconds,
      unlockMethod: snapshot.unlockMethod,
      unlocked: !snapshot.enabled,
    );
  }

  PrivacyState copyWith({
    bool? enabled,
    bool? hasPin,
    int? graceSeconds,
    String? unlockMethod,
    bool? unlocked,
    int? failedAttempts,
    DateTime? cooldownUntil,
    bool clearCooldown = false,
    DateTime? backgroundAt,
    bool clearBackgroundAt = false,
    bool? authInProgress,
    bool? biometricAvailable,
    bool? skipNextResume,
  }) {
    return PrivacyState(
      enabled: enabled ?? this.enabled,
      hasPin: hasPin ?? this.hasPin,
      graceSeconds: graceSeconds ?? this.graceSeconds,
      unlockMethod: unlockMethod ?? this.unlockMethod,
      unlocked: unlocked ?? this.unlocked,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      cooldownUntil:
          clearCooldown ? null : (cooldownUntil ?? this.cooldownUntil),
      backgroundAt:
          clearBackgroundAt ? null : (backgroundAt ?? this.backgroundAt),
      authInProgress: authInProgress ?? this.authInProgress,
      biometricAvailable: biometricAvailable ?? this.biometricAvailable,
      skipNextResume: skipNextResume ?? this.skipNextResume,
    );
  }
}

enum PinVerifyResult { success, wrong, lockedOut }

class PrivacyController extends StateNotifier<PrivacyState> {
  PrivacyController(this._repository, PrivacySnapshot snapshot)
      : super(PrivacyState.fromSnapshot(snapshot));

  final PrivacyRepository _repository;

  bool get locked => state.enabled && !state.unlocked;

  bool get cooldownActive {
    final until = state.cooldownUntil;
    return until != null && until.isAfter(DateTime.now());
  }

  int get cooldownSecondsRemaining {
    final until = state.cooldownUntil;
    if (until == null) return 0;
    final seconds = until.difference(DateTime.now()).inSeconds;
    return seconds > 0 ? seconds : 0;
  }

  int get remainingAttempts {
    if (cooldownActive) return 0;
    final remainder = state.failedAttempts % 5;
    return remainder == 0 ? 5 : 5 - remainder;
  }

  Future<void> enable() async {
    await _repository.setEnabled(true);
    state = state.copyWith(
      enabled: true,
      unlocked: true,
      failedAttempts: 0,
      clearCooldown: true,
    );
  }

  Future<void> disable() async {
    await _repository.setEnabled(false);
    state = state.copyWith(
      enabled: false,
      unlocked: true,
      failedAttempts: 0,
      clearCooldown: true,
      clearBackgroundAt: true,
    );
  }

  Future<void> setGraceSeconds(int seconds) async {
    final normalized = normalizeGrace(seconds);
    await _repository.setGraceSeconds(normalized);
    state = state.copyWith(graceSeconds: normalized);
  }

  /// 切换默认解锁方式；指纹不可用时拒绝切到指纹优先。
  Future<bool> setUnlockMethod(String method) async {
    final normalized = normalizeUnlockMethod(method);
    if (normalized == unlockMethodBiometric && !state.biometricAvailable) {
      return false;
    }
    await _repository.setUnlockMethod(normalized);
    state = state.copyWith(unlockMethod: normalized);
    return true;
  }

  Future<void> savePin(
    String pin, {
    required bool enableAfter,
    required bool unlockAfter,
  }) async {
    await _repository.setPin(pin);
    if (enableAfter) {
      await _repository.setEnabled(true);
    }
    state = state.copyWith(
      hasPin: true,
      enabled: enableAfter ? true : state.enabled,
      unlocked: unlockAfter ? true : state.unlocked,
      failedAttempts: 0,
      clearCooldown: true,
    );
  }

  Future<PinVerifyResult> verifyPin(String pin) async {
    if (cooldownActive) return PinVerifyResult.lockedOut;
    final ok = await _repository.verifyPin(pin);
    if (ok) {
      state = state.copyWith(
        unlocked: true,
        failedAttempts: 0,
        clearCooldown: true,
      );
      return PinVerifyResult.success;
    }

    final attempts = state.failedAttempts + 1;
    DateTime? cooldown;
    if (attempts % 5 == 0) {
      final level = attempts ~/ 5;
      final seconds = switch (level) {
        1 => 30,
        2 => 60,
        3 => 120,
        _ => 300,
      };
      cooldown = DateTime.now().add(Duration(seconds: seconds));
    }
    state = state.copyWith(
      failedAttempts: attempts,
      cooldownUntil: cooldown,
      clearCooldown: cooldown == null,
    );
    return cooldown == null ? PinVerifyResult.wrong : PinVerifyResult.lockedOut;
  }

  Future<BiometricResult> authenticateBiometric(String purpose) async {
    beginAuth();
    try {
      final result = await _repository.authenticate(purpose);
      if (result == BiometricResult.success && purpose == 'unlock') {
        state = state.copyWith(
          unlocked: true,
          failedAttempts: 0,
          clearCooldown: true,
        );
      }
      return result;
    } finally {
      endAuth();
    }
  }

  Future<void> loadBiometricAvailability() async {
    final available = await _repository.canAuthenticate();
    if (!mounted) return;
    state = state.copyWith(biometricAvailable: available);
  }

  void beginAuth() {
    state = state.copyWith(authInProgress: true, skipNextResume: false);
  }

  void endAuth() {
    if (!mounted) return;
    state = state.copyWith(authInProgress: false, skipNextResume: true);
  }

  /// 进入后台：只记录时间，不立即锁定；宽限期在回到前台时判断。
  void markBackground([DateTime? now]) {
    if (state.authInProgress) return;
    state = state.copyWith(
      backgroundAt: state.backgroundAt ?? (now ?? DateTime.now()),
      skipNextResume: false,
    );
  }

  /// 回到前台：按宽限期决定是否锁定。
  void evaluateResume([DateTime? now]) {
    if (state.authInProgress) return;
    if (state.skipNextResume) {
      state = state.copyWith(skipNextResume: false);
      return;
    }
    if (!state.enabled) {
      state = state.copyWith(clearBackgroundAt: true);
      return;
    }

    final current = now ?? DateTime.now();
    final leftAt = state.backgroundAt;
    final grace = state.graceSeconds;
    final needLock =
        leftAt == null || current.difference(leftAt).inSeconds >= grace;
    state = state.copyWith(
      unlocked: needLock ? false : state.unlocked,
      clearBackgroundAt: true,
      skipNextResume: false,
    );
  }

  void lockNow() {
    if (!state.enabled) return;
    state = state.copyWith(unlocked: false);
  }
}

final privacyRepositoryProvider = Provider<PrivacyRepository>((ref) {
  return PrivacyRepository();
});

/// 被门禁拦截前想去的位置；解锁或重置后回到这里。
final pendingLocationProvider = StateProvider<String>((ref) => '/home');

/// main() 会用真实配置覆盖；默认值用于测试或降级场景。
final privacyInitialSnapshotProvider = Provider<PrivacySnapshot>((ref) {
  return PrivacySnapshot.empty();
});

final privacyControllerProvider =
    StateNotifierProvider<PrivacyController, PrivacyState>((ref) {
  final repository = ref.watch(privacyRepositoryProvider);
  final snapshot = ref.watch(privacyInitialSnapshotProvider);
  return PrivacyController(repository, snapshot);
});

/// 设置页宽限期选项的展示文案。
String graceLabel(int seconds) => switch (seconds) {
      0 => '立即',
      30 => '30 秒',
      60 => '1 分钟',
      180 => '3 分钟',
      300 => '5 分钟',
      _ => '$seconds 秒',
    };

/// 设置页解锁方式条目的展示文案。
String unlockMethodLabel(String method) =>
    method == unlockMethodBiometric ? '指纹优先' : '密码优先';

/// 供测试使用：不依赖 Flutter UI 的宽限期判定。
bool shouldLockAfterBackground({
  required DateTime? leftAt,
  required DateTime now,
  required int graceSeconds,
}) {
  if (leftAt == null) return true;
  return now.difference(leftAt).inSeconds >= graceSeconds;
}
