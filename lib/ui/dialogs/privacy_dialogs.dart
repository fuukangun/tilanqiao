import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/privacy_channel.dart';
import '../../state/privacy_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/pin_input.dart';

/// P22 关闭隐私模式 / 修改密码前的二次验证。
Future<bool> showPrivacyVerifyDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0x57121823),
    builder: (context) => _PrivacyVerifyDialog(title: title, message: message),
  );
  return result ?? false;
}

class _PrivacyVerifyDialog extends ConsumerStatefulWidget {
  final String title;
  final String message;

  const _PrivacyVerifyDialog({required this.title, required this.message});

  @override
  ConsumerState<_PrivacyVerifyDialog> createState() =>
      _PrivacyVerifyDialogState();
}

class _PrivacyVerifyDialogState extends ConsumerState<_PrivacyVerifyDialog> {
  String _pin = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(privacyControllerProvider.notifier).loadBiometricAvailability();
    });
  }

  void _onKey(String key) {
    if (_busy) return;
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
    if (result == PinVerifyResult.success) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _pin = '';
      _error = result == PinVerifyResult.lockedOut
          ? '尝试次数过多，请 ${controller.cooldownSecondsRemaining} 秒后重试'
          : '密码错误，还可尝试 ${controller.remainingAttempts} 次';
    });
  }

  Future<void> _authenticate() async {
    setState(() => _busy = true);
    final result = await ref
        .read(privacyControllerProvider.notifier)
        .authenticateBiometric('unlock');
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == BiometricResult.success) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _error =
          result == BiometricResult.lockout ? '指纹已被系统锁定，请使用密码' : '指纹验证未通过，请重试';
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final privacy = ref.watch(privacyControllerProvider);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF18212F).withValues(alpha: 0.18),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 20,
                  color: AppColors.brand,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: palette.muted,
                  height: 1.65,
                ),
              ),
              const SizedBox(height: 14),
              PinDots(filled: _pin.length, error: _error != null),
              SizedBox(
                height: 26,
                child: Center(
                  child: Text(
                    _error ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: palette.exp),
                  ),
                ),
              ),
              PinKeypad(onKey: _onKey, enabled: !_busy),
              if (privacy.biometricAvailable) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: _busy ? null : _authenticate,
                  icon: const Icon(Icons.fingerprint_rounded, size: 18),
                  label: const Text('改用指纹验证'),
                ),
              ],
              const SizedBox(height: 2),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
