import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/privacy_repository.dart';
import '../../state/privacy_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/pin_input.dart';

enum PinPageMode { setup, change, reset }

PinPageMode pinPageModeFrom(String value) => switch (value) {
      'change' => PinPageMode.change,
      'reset' => PinPageMode.reset,
      _ => PinPageMode.setup,
    };

class PrivacyPinPage extends ConsumerStatefulWidget {
  final PinPageMode mode;

  const PrivacyPinPage({super.key, this.mode = PinPageMode.setup});

  @override
  ConsumerState<PrivacyPinPage> createState() => _PrivacyPinPageState();
}

class _PrivacyPinPageState extends ConsumerState<PrivacyPinPage> {
  String _first = '';
  String _current = '';
  int _step = 0;
  String? _error;
  bool _saving = false;

  String get _title => switch (widget.mode) {
        PinPageMode.setup => '设置隐私密码',
        PinPageMode.change => '修改隐私密码',
        PinPageMode.reset => '设置新密码',
      };

  String get _heroTitle => _step == 0 ? '输入 6 位密码' : '再输入一次';

  String get _subtitle => switch (widget.mode) {
        PinPageMode.setup => '用于解锁隐私模式，请务必记住',
        PinPageMode.change => '验证已通过，请输入新的 6 位密码',
        PinPageMode.reset => '指纹验证通过，请设置新的 6 位密码',
      };

  /// 底部提示的第二行：说明密码存放方式，随模式变化。
  String get _hint => widget.mode == PinPageMode.reset
      ? '重置只覆盖密码，不会关闭隐私模式，也不影响宽限期与账目数据。'
      : '密码只保存在本机；忘记时可在解锁页用系统指纹重置。';

  void _onKey(String key) {
    if (_saving) return;
    if (key == 'back') {
      if (_current.isEmpty) return;
      setState(() {
        _current = _current.substring(0, _current.length - 1);
        _error = null;
      });
      return;
    }
    if (_current.length >= 6) return;
    final next = '$_current$key';
    setState(() {
      _current = next;
      _error = null;
    });
    if (next.length == 6) {
      _complete(next);
    }
  }

  Future<void> _complete(String pin) async {
    if (_step == 0) {
      // 弱密码在第一次输入就拦下：否则要等确认步输满 12 位才被退回第一步。
      if (isWeakPin(pin)) {
        setState(() {
          _error = '请勿使用 6 位相同数字';
          _current = '';
        });
        return;
      }
      setState(() {
        _first = pin;
        _current = '';
        _step = 1;
      });
      return;
    }

    if (pin != _first) {
      setState(() {
        _error = '两次密码不一致，请重新输入';
        _first = '';
        _current = '';
        _step = 0;
      });
      return;
    }

    // 兜底：第一步已拦截弱密码，正常不会走到这里。
    if (isWeakPin(pin)) {
      setState(() {
        _error = '请勿使用 6 位相同数字';
        _first = '';
        _current = '';
        _step = 0;
      });
      return;
    }

    setState(() => _saving = true);
    // 先拿到 router：保存会触发隐私状态更新，页面可能被重建，
    // 之后再依赖本页 context 导航就不可靠了。
    final router = GoRouter.of(context);
    final isReset = widget.mode == PinPageMode.reset;
    final pending = isReset ? ref.read(pendingLocationProvider) : null;
    try {
      await ref.read(privacyControllerProvider.notifier).savePin(
            pin,
            enableAfter: widget.mode == PinPageMode.setup,
            unlockAfter: widget.mode != PinPageMode.change,
          );
      if (isReset) {
        router.go(pending ?? '/home');
      } else if (router.canPop()) {
        router.pop();
      } else {
        router.go('/settings');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '保存失败，请重试';
        _first = '';
        _current = '';
        _step = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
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
                  _title,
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
                      const SizedBox(height: 18),
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: palette.brandSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.lock_outline_rounded,
                          size: 24,
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _heroTitle,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.muted,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 22),
                      PinDots(
                        filled: _current.length,
                        error: _error != null,
                      ),
                      SizedBox(
                        height: 28,
                        child: Center(
                          child: Text(
                            _error ?? '',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.exp,
                            ),
                          ),
                        ),
                      ),
                      if (_saving)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      PinKeypad(
                        onKey: _onKey,
                        enabled: !_saving,
                      ),
                      const SizedBox(height: 14),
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
                                '密码为 6 位数字，不能全部相同。\n$_hint',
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
