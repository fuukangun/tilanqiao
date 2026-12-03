import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../theme/app_theme.dart';

/// 把底部导航占用的高度告知子树，供贴底浮层避让。
///
/// 底部导航是叠在 body 之上的浮层，`Scaffold` 并不知道它占了多少高度，
/// 所以任何贴底浮层（提示、撤销条）都必须自己往上让。
/// 只有 `ShellRoute` 子树能读到它——全屏二级页读不到，正是我们想要的。
class BottomBarInset extends InheritedWidget {
  /// 不含 `viewPadding.bottom`，调用方自行叠加安全区。
  final double height;

  const BottomBarInset({
    super.key,
    required this.height,
    required super.child,
  });

  static double? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<BottomBarInset>()
      ?.height;

  @override
  bool updateShouldNotify(BottomBarInset old) => old.height != height;
}

/// 底部导航：首页 / 明细 / ＋ / 报表 / 设置，中间为凸起的圆形按钮。
class AppShell extends StatelessWidget {
  final Widget child;
  final String location;

  const AppShell({super.key, required this.child, required this.location});

  static const _routes = ['/home', '/transactions', '/report', '/settings'];

  int _index() {
    if (location.startsWith('/transactions')) return 1;
    if (location.startsWith('/report')) return 2;
    if (location.startsWith('/settings')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final index = _index();

    return Scaffold(
      backgroundColor: palette.bg,
      // 键盘弹出时不挤压外壳，避免底部导航被顶起来；
      // 需要键盘的界面（记一笔、筛选弹层）自己处理 inset。
      resizeToAvoidBottomInset: false,
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: BottomBarInset(height: bottomBarHeight, child: child),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _BottomBar(
              index: index,
              palette: palette,
              onSelect: (i) => context.go(_routes[i]),
              onAdd: () => context.push('/entry'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final AppPalette palette;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  const _BottomBar({
    required this.index,
    required this.palette,
    required this.onSelect,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final inactive =
        palette.isDark ? const Color(0xFF7C8798) : const Color(0xFFA6AFBC);

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(top: BorderSide(color: palette.line, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: bottomBarHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _NavItem(
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      label: '首页',
                      active: index == 0,
                      color: inactive,
                      onTap: () => onSelect(0),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.list_alt_outlined,
                      activeIcon: Icons.list_alt_rounded,
                      label: '明细',
                      active: index == 1,
                      color: inactive,
                      onTap: () => onSelect(1),
                    ),
                  ),
                  const Expanded(child: SizedBox()),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.show_chart_rounded,
                      activeIcon: Icons.show_chart_rounded,
                      label: '报表',
                      active: index == 2,
                      color: inactive,
                      onTap: () => onSelect(2),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.settings_outlined,
                      activeIcon: Icons.settings_rounded,
                      label: '设置',
                      active: index == 3,
                      color: inactive,
                      onTap: () => onSelect(3),
                    ),
                  ),
                ],
              ),
              // 与「图标 + 文字」整体的垂直中心对齐（不是只对齐图标）。
              // 两者都在这条 62px 的栏里居中，所以直接铺满后 Center 即可，
              // 不用写死 top 值。
              Positioned.fill(
                child: Center(
                  child: Semantics(
                    label: '记一笔',
                    button: true,
                    child: GestureDetector(
                      onTap: onAdd,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.brand.withValues(alpha: 0.28),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.add_rounded,
                            color: Colors.white, size: 22),
                      ),
                    ),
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

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = active ? AppColors.brand : color;
    return InkResponse(
      onTap: onTap,
      radius: 34,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(active ? activeIcon : icon, size: 19, color: tint),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: tint,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
