import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/privacy_providers.dart';

/// 包裹解锁/重置/设置密码页：等页面首帧渲染后再移除原生遮挡层，
/// 避免回到前台时业务内容在路由跳转前短暂露出。
class PrivacyCoverReveal extends ConsumerStatefulWidget {
  final Widget child;

  const PrivacyCoverReveal({super.key, required this.child});

  @override
  ConsumerState<PrivacyCoverReveal> createState() => _PrivacyCoverRevealState();
}

class _PrivacyCoverRevealState extends ConsumerState<PrivacyCoverReveal>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reveal();
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(privacyRepositoryProvider).hideCover();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reveal();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
