import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/privacy_channel.dart';
import '../../state/privacy_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class PrivacyResetPage extends ConsumerStatefulWidget {
  const PrivacyResetPage({super.key});

  @override
  ConsumerState<PrivacyResetPage> createState() => _PrivacyResetPageState();
}

class _PrivacyResetPageState extends ConsumerState<PrivacyResetPage> {
  bool _checking = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ref
        .read(privacyControllerProvider.notifier)
        .loadBiometricAvailability();
    if (!mounted) return;
    setState(() => _checking = false);
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(privacyControllerProvider.notifier)
        .authenticateBiometric('reset');
    if (!mounted) return;
    setState(() => _busy = false);

    if (result == BiometricResult.success) {
      context.push('/privacy/pin?mode=reset');
      return;
    }
    final message = switch (result) {
      BiometricResult.lockout => '指纹已被系统锁定，请稍后重试或从备份恢复',
      BiometricResult.unavailable => '当前设备无法使用指纹，请从备份恢复',
      BiometricResult.canceled => '已取消验证',
      _ => '验证未通过，请重试',
    };
    setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final privacy = ref.watch(privacyControllerProvider);
    final available = privacy.biometricAvailable && !_checking;

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            children: [
              ScreenHead(
                leading: SquareIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  size: 30,
                  semanticLabel: '返回',
                  onTap: () => context.pop(),
                ),
                title: Text(
                  '忘记密码？',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: palette.brandSoft,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          size: 30,
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '用指纹重置密码',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '验证身份后设置新的 6 位密码，无需输入旧密码',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.muted,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            _StepRow(index: 1, text: '系统指纹验证身份'),
                            const SizedBox(height: 10),
                            _StepRow(index: 2, text: '设置并确认新密码'),
                            const SizedBox(height: 10),
                            _StepRow(index: 3, text: '自动解锁并回到原页面'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy || !available ? null : _verify,
                          icon: const Icon(Icons.fingerprint_rounded, size: 20),
                          label: Text(_busy ? '正在验证…' : '验证指纹，重置密码'),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: palette.exp),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: palette.isDark
                              ? const Color(0xFF2C2618)
                              : const Color(0xFFFFF6E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: Color(0xFFBA7517),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                available
                                    ? '重置只覆盖密码，不会关闭隐私模式，也不影响宽限期与账目数据。'
                                    : '当前设备未录入指纹或指纹不可用。请先在系统设置中录入指纹，或从备份恢复数据。',
                                style: const TextStyle(
                                  fontSize: 11,
                                  height: 1.55,
                                  color: Color(0xFF8A6320),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => context.pop(),
                        child: const Text('返回解锁页'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final int index;
  final String text;

  const _StepRow({required this.index, required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.brandSoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$index',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.brand,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Text(
          text,
          style: TextStyle(fontSize: 12, color: palette.ink),
        ),
      ],
    );
  }
}
