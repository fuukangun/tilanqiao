import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/privacy_channel.dart';
import '../../state/privacy_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/pin_input.dart';

class UnlockPage extends ConsumerStatefulWidget {
  const UnlockPage({super.key});

  @override
  ConsumerState<UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends ConsumerState<UnlockPage> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  bool _autoTried = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final controller = ref.read(privacyControllerProvider.notifier);
      if (!controller.cooldownActive &&
          (_error?.startsWith('尝试次数过多') ?? false)) {
        setState(() => _error = null);
      } else {
        setState(() {});
      }
    });
  }

  /// 默认方式为「指纹优先」时，进入页面即唤起系统指纹；每次进页只自动尝试一次，
  /// 取消后不再骚扰，用户可继续输入密码或手动点指纹按钮。
  Future<void> _bootstrap() async {
    final controller = ref.read(privacyControllerProvider.notifier);
    await controller.loadBiometricAvailability();
    if (!mounted) return;
    final state = ref.read(privacyControllerProvider);
    if (_autoTried || !state.biometricFirst || !state.biometricAvailable) return;
    if (controller.cooldownActive) return;
    _autoTried = true;
    await _authenticate();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _onKey(String key) {
    final controller = ref.read(privacyControllerProvider.notifier);
    if (_busy || controller.cooldownActive) return;
    if (key == 'back') {
      if (_pin.isEmpty) return;
      setState(() {
        _pin = _pin.substring(0, _pin.length - 1);
        _error = null;
      });
      return;
    }
    if (_pin.length >= 6) return;
    final next = '$_pin$key';
    setState(() {
      _pin = next;
      _error = null;
    });
    if (next.length == 6) {
      _verify(next);
    }
  }

  Future<void> _verify(String pin) async {
    setState(() => _busy = true);
    final controller = ref.read(privacyControllerProvider.notifier);
    final result = await controller.verifyPin(pin);
    if (!mounted) return;
    setState(() => _busy = false);

    switch (result) {
      case PinVerifyResult.success:
        context.go(ref.read(pendingLocationProvider));
      case PinVerifyResult.lockedOut:
        setState(() {
          _pin = '';
          _error = '尝试次数过多，请 ${controller.cooldownSecondsRemaining} 秒后重试';
        });
      case PinVerifyResult.wrong:
        setState(() {
          _pin = '';
          _error = '密码错误，还可尝试 ${controller.remainingAttempts} 次';
        });
    }
  }

  Future<void> _authenticate() async {
    final controller = ref.read(privacyControllerProvider.notifier);
    setState(() => _busy = true);
    final result = await controller.authenticateBiometric('unlock');
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == BiometricResult.success) {
      context.go(ref.read(pendingLocationProvider));
      return;
    }
    final message = switch (result) {
      BiometricResult.lockout => '指纹已被系统锁定，请使用密码解锁',
      BiometricResult.unavailable => '当前设备无法使用指纹，请使用密码',
      BiometricResult.canceled => _pin.isEmpty ? '已取消，可输入密码解锁' : null,
      _ => '指纹验证未通过，请重试或使用密码',
    };
    if (message != null) {
      setState(() => _error = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final privacy = ref.watch(privacyControllerProvider);
    final controller = ref.read(privacyControllerProvider.notifier);
    final cooldown = controller.cooldownActive;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: palette.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: [
                const Spacer(flex: 2),
                const AppLogo(size: 58),
                const SizedBox(height: 14),
                Text(
                  '隐私模式已开启',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  privacy.biometricFirst && privacy.biometricAvailable
                      ? '请验证指纹，或输入 6 位密码'
                      : '请输入 6 位密码或使用指纹解锁',
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
                const SizedBox(height: 24),
                PinDots(filled: _pin.length, error: _error != null),
                SizedBox(
                  height: 34,
                  child: Center(
                    child: Text(
                      cooldown
                          ? '请 ${controller.cooldownSecondsRemaining} 秒后重试'
                          : (_error ?? ''),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.exp,
                      ),
                    ),
                  ),
                ),
                PinKeypad(
                  onKey: _onKey,
                  enabled: !_busy && !cooldown,
                ),
                const SizedBox(height: 12),
                if (privacy.biometricAvailable)
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _authenticate,
                      icon: const Icon(Icons.fingerprint_rounded, size: 20),
                      label: const Text('使用指纹解锁'),
                    ),
                  ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed:
                      _busy ? null : () => context.push('/privacy/reset'),
                  child: const Text('忘记密码？'),
                ),
                const Spacer(flex: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
