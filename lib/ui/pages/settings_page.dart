import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../state/app_providers.dart';
import '../../state/privacy_providers.dart';
import '../../state/widget_providers.dart';
import '../../theme/app_theme.dart';
import '../dialogs/app_dialogs.dart';
import '../dialogs/privacy_dialogs.dart';
import '../sheets/budget_sheet.dart';
import '../widgets/app_snack.dart';
import '../widgets/common_widgets.dart';

/// P09 设置：分类管理、备份导入导出、主题与隐私说明。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
        ThemeMode.system => '跟随系统',
      };

  Future<void> _pickTheme(BuildContext context, WidgetRef ref) async {
    final palette = AppPalette.of(context);
    final current = ref.read(themeModeProvider);

    final result = await showModalBottomSheet<ThemeMode>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheet)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              const SheetHeader(title: '主题模式'),
              for (final entry in const [
                [ThemeMode.system, '跟随系统'],
                [ThemeMode.light, '浅色'],
                [ThemeMode.dark, '深色'],
              ])
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(entry[0] as ThemeMode),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: palette.line.withValues(alpha: 0.7),
                          width: 0.5,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          entry[1] as String,
                          style: TextStyle(fontSize: 13, color: palette.ink),
                        ),
                        const Spacer(),
                        if (current == entry[0])
                          const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: AppColors.brand,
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

    if (result == null) return;
    ref.read(themeModeProvider.notifier).state = result;
    await ref.read(repositoryProvider).setTheme(themeModeToString(result));
  }

  Future<void> _showCurrency(BuildContext context) async {
    await showConfirmDialog(
      context,
      icon: Icons.info_outline_rounded,
      title: '货币',
      message: '当前固定为人民币（¥），金额以「分」为单位存储，'
          '备份文件的 currency 字段会写入 CNY。',
      confirmLabel: '知道了',
      cancelLabel: '关闭',
      danger: false,
    );
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showClearDataDialog(
      context,
      onExportFirst: () => context.push('/export'),
    );
    if (!confirmed) return;
    await ref.read(repositoryProvider).clearAll();
    if (!context.mounted) return;
    context.go('/home');
  }

  void _toast(BuildContext context, String message) {
    showAppSnack(context, message);
  }

  /// 「小组件显示金额」开关。
  ///
  /// 先落库再改内存值：`WidgetSync` 推快照时直接读库，顺序反了会先推一次旧值。
  Future<void> _toggleShowAmount(
    BuildContext context,
    WidgetRef ref,
    bool next,
  ) async {
    await ref.read(repositoryProvider).setWidgetShowAmount(next);
    ref.read(widgetShowAmountProvider.notifier).state = next;
    if (!context.mounted) return;
    _toast(context, next ? '桌面将显示金额' : '桌面金额已隐藏，体型与百分比保留');
  }

  /// P31 默认每月预算：保存时若本月尚无记录，会在同一事务里生成当月快照，
  /// 因此提示文案要区分「本月被同步设置」与「本月保持不变」。
  Future<void> _editDefaultBudget(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(repositoryProvider);
    final current = ref.read(defaultBudgetProvider).asData?.value;

    final result = await showBudgetSheet(
      context,
      mode: BudgetSheetMode.defaultBudget,
      initialCents: current,
    );
    if (result == null) return;

    if (result.cleared) {
      await repository.clearDefaultBudget();
      if (!context.mounted) return;
      _toast(context, '已清除默认每月预算');
      return;
    }

    final generated = await repository.saveDefaultBudget(result.amountCents);
    if (!context.mounted) return;
    final amount = '¥${formatCents(result.amountCents!)}';
    _toast(
      context,
      generated ? '默认预算已保存，本月预算已设为 $amount' : '默认预算已更新，本月预算保持不变',
    );
  }

  Future<void> _togglePrivacy(
    BuildContext context,
    WidgetRef ref,
    bool next,
  ) async {
    final privacy = ref.read(privacyControllerProvider);
    final controller = ref.read(privacyControllerProvider.notifier);

    if (next) {
      if (!privacy.hasPin) {
        context.push('/privacy/pin');
        return;
      }
      await controller.enable();
      if (context.mounted) _toast(context, '隐私模式已开启');
      return;
    }

    final verified = await showPrivacyVerifyDialog(
      context,
      title: '关闭隐私模式',
      message: '请验证密码或指纹，确认是你本人操作',
    );
    if (!verified) return;
    await controller.disable();
    if (context.mounted) _toast(context, '隐私模式已关闭');
  }

  Future<void> _pickGrace(BuildContext context, WidgetRef ref) async {
    final palette = AppPalette.of(context);
    final current = ref.read(privacyControllerProvider).graceSeconds;

    final result = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              const SheetHeader(title: '解锁宽限期'),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '后台返回时，多久内无需重新解锁',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              ),
              for (final seconds in privacyGraceOptions)
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(seconds),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: palette.line.withValues(alpha: 0.7),
                          width: 0.5,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          graceLabel(seconds),
                          style: TextStyle(fontSize: 13, color: palette.ink),
                        ),
                        if (seconds == privacyMaxGraceSeconds) ...[
                          const SizedBox(width: 6),
                          Text(
                            '上限',
                            style: TextStyle(
                              fontSize: 10,
                              color: palette.muted,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (current == seconds)
                          const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: AppColors.brand,
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                '冷启动始终需要解锁；多任务遮挡不受宽限期影响。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: palette.muted),
              ),
            ],
          ),
        ),
      ),
    );

    if (result == null) return;
    await ref.read(privacyControllerProvider.notifier).setGraceSeconds(result);
  }

  Future<void> _pickUnlockMethod(BuildContext context, WidgetRef ref) async {
    // 打开弹层前先问一次系统，避免把「不可用」误报成可选。
    await ref
        .read(privacyControllerProvider.notifier)
        .loadBiometricAvailability();
    if (!context.mounted) return;

    final palette = AppPalette.of(context);
    final privacy = ref.read(privacyControllerProvider);
    final available = privacy.biometricAvailable;

    final result = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              const SheetHeader(title: '解锁方式'),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '进入 App 时默认用哪种方式解锁',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              ),
              _UnlockMethodRow(
                title: '密码优先',
                subtitle: '停在密码键盘，需要时再点指纹',
                icon: Icons.password_rounded,
                selected: privacy.unlockMethod == unlockMethodPin,
                enabled: true,
                palette: palette,
                onTap: () => Navigator.of(context).pop(unlockMethodPin),
              ),
              _UnlockMethodRow(
                title: '指纹优先',
                subtitle: available ? '进入解锁页即唤起系统指纹' : '当前设备不可用（未录入或未开启）',
                icon: Icons.fingerprint_rounded,
                selected: privacy.unlockMethod == unlockMethodBiometric,
                enabled: available,
                palette: palette,
                onTap: () => Navigator.of(context).pop(unlockMethodBiometric),
              ),
              const SizedBox(height: 8),
              Text(
                '两种方式始终互为备份，指纹不可用时可随时改用密码。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: palette.muted),
              ),
            ],
          ),
        ),
      ),
    );

    if (result == null || !context.mounted) return;
    final ok = await ref
        .read(privacyControllerProvider.notifier)
        .setUnlockMethod(result);
    if (!context.mounted) return;
    _toast(context, ok ? '解锁方式已更新' : '当前设备不支持指纹，已保留密码优先');
  }

  Future<void> _changePin(BuildContext context) async {
    final verified = await showPrivacyVerifyDialog(
      context,
      title: '修改隐私密码',
      message: '请先验证当前密码或指纹',
    );
    if (!verified || !context.mounted) return;
    context.push('/privacy/pin?mode=change');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final categories = ref.watch(categoriesProvider).asData?.value ?? [];
    final themeMode = ref.watch(themeModeProvider);
    final privacy = ref.watch(privacyControllerProvider);
    final defaultBudgetCents = ref.watch(defaultBudgetProvider).asData?.value;
    // 桌面小组件实例数：从原生查一次，拿不到就按 0 处理（显示「未添加」）。
    final widgetCount =
        ref.watch(widgetInstanceCountProvider).asData?.value ?? 0;
    final showAmount = ref.watch(widgetShowAmountProvider);

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          children: [
            ScreenHead(
              title: Text(
                '设置',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                  letterSpacing: -0.3,
                ),
              ),
              trailing: Text(
                'v$appVersion',
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Row(
                children: [
                  const AppLogo(size: 44),
                  const SizedBox(width: 11),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '别做假账骗自己',
                        style: TextStyle(fontSize: 11, color: palette.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _Group(
              title: '分类',
              palette: palette,
              items: [
                _SetItem(
                  icon: Icons.palette_outlined,
                  label: '分类管理',
                  tail: '${categories.length} 个',
                  palette: palette,
                  onTap: () => context.push('/categories'),
                ),
              ],
            ),
            _Group(
              title: '数据管理',
              palette: palette,
              items: [
                _SetItem(
                  icon: Icons.file_download_outlined,
                  label: '导出备份',
                  tail: '',
                  palette: palette,
                  onTap: () => context.push('/export'),
                ),
                _SetItem(
                  icon: Icons.file_upload_outlined,
                  label: '导入备份',
                  tail: '',
                  palette: palette,
                  onTap: () => context.push('/import'),
                ),
                _SetItem(
                  icon: Icons.delete_outline_rounded,
                  label: '清空全部数据',
                  tail: '',
                  palette: palette,
                  danger: true,
                  onTap: () => _clearAll(context, ref),
                ),
              ],
            ),
            _Group(
              title: '偏好',
              palette: palette,
              items: [
                _SetItem(
                  icon: Icons.contrast_rounded,
                  label: '主题模式',
                  tail: _themeLabel(themeMode),
                  palette: palette,
                  onTap: () => _pickTheme(context, ref),
                ),
                _SetItem(
                  icon: Icons.track_changes_rounded,
                  label: '默认每月预算',
                  subtitle: '修改只影响之后新生成的月份',
                  tail: defaultBudgetCents == null
                      ? '未设置'
                      : '¥${formatCents(defaultBudgetCents)}',
                  highlight: defaultBudgetCents != null,
                  palette: palette,
                  onTap: () => _editDefaultBudget(context, ref),
                ),
                _SwitchItem(
                  icon: Icons.shield_outlined,
                  label: '隐私模式',
                  subtitle: '进入需验证 · 多任务隐藏；桌面金额单独控制',
                  value: privacy.enabled,
                  palette: palette,
                  onChanged: (next) => _togglePrivacy(context, ref, next),
                ),
                if (privacy.enabled) ...[
                  _SetItem(
                    icon: Icons.lock_open_rounded,
                    label: '解锁方式',
                    tail: unlockMethodLabel(privacy.unlockMethod),
                    palette: palette,
                    onTap: () => _pickUnlockMethod(context, ref),
                  ),
                  _SetItem(
                    icon: Icons.timer_outlined,
                    label: '解锁宽限期',
                    tail: graceLabel(privacy.graceSeconds),
                    palette: palette,
                    onTap: () => _pickGrace(context, ref),
                  ),
                  _SetItem(
                    icon: Icons.password_rounded,
                    label: '修改隐私密码',
                    tail: '',
                    palette: palette,
                    onTap: () => _changePin(context),
                  ),
                ],
                _SetItem(
                  icon: Icons.work_outline_rounded,
                  label: '货币',
                  tail: '人民币 ¥',
                  palette: palette,
                  onTap: () => _showCurrency(context),
                ),
              ],
            ),
            _Group(
              title: '桌面',
              palette: palette,
              items: [
                _SetItem(
                  icon: Icons.widgets_outlined,
                  label: '桌面小组件 · 橘座粮仓',
                  subtitle: '用一只橘猫记住本月预算',
                  tail: widgetCount > 0 ? '已添加 $widgetCount 个' : '未添加',
                  highlight: widgetCount > 0,
                  palette: palette,
                  onTap: () => context.push('/widget/guide'),
                ),
                _SwitchItem(
                  icon: Icons.visibility_outlined,
                  label: '小组件显示金额',
                  subtitle: '关闭后桌面金额变为 ¥•••，百分比与体重保留',
                  value: showAmount,
                  palette: palette,
                  onChanged: (next) => _toggleShowAmount(context, ref, next),
                ),
              ],
            ),
            _Group(
              title: '关于',
              palette: palette,
              items: [
                _SetItem(
                  icon: Icons.shield_outlined,
                  label: '关于与隐私',
                  tail: '纯本地运行',
                  palette: palette,
                  onTap: () => context.push('/about'),
                ),
              ],
            ),
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: palette.isDark
                    ? const Color(0xFF16301F)
                    : const Color(0xFFE9F6F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 16,
                    color: palette.isDark
                        ? const Color(0xFF3FBF7F)
                        : AppColors.teal,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '纯本地运行',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.isDark
                                ? const Color(0xFF3FBF7F)
                                : AppColors.teal,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '数据保存在你的手机里，换手机时用备份文件迁移。',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.5,
                            color: palette.isDark
                                ? const Color(0xFF6E9C88)
                                : const Color(0xFF4B7D6D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final String title;
  final AppPalette palette;
  final List<Widget> items;

  const _Group({
    required this.title,
    required this.palette,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6, left: 4),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: palette.muted,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            ),
          ),
        ),
        ...items,
      ],
    );
  }
}

/// 带开关的设置项。开启态整条高亮成品牌浅底，让「当前生效的选项」一眼可见。
class _SwitchItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final AppPalette palette;
  final ValueChanged<bool> onChanged;

  const _SwitchItem({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.palette,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: value ? palette.brandSoft : palette.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => onChanged(!value),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: value ? AppColors.brand : const Color(0xFF66738A),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: value ? FontWeight.w600 : FontWeight.w400,
                          color: value ? AppColors.brand : palette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 10.5,
                          color:
                              value ? const Color(0xFF6680C8) : palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: value,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppColors.brand,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SetItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tail;
  final AppPalette palette;
  final VoidCallback onTap;
  final bool danger;

  /// 可选第二行说明，用于需要解释语义边界的条目（如默认每月预算）。
  final String? subtitle;

  /// 尾巴用品牌色加粗，突出「这是当前生效的值」。
  final bool highlight;

  const _SetItem({
    required this.icon,
    required this.label,
    required this.tail,
    required this.palette,
    required this.onTap,
    this.danger = false,
    this.subtitle,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: danger ? palette.exp : const Color(0xFF66738A),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: subtitle == null
                      ? Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            color: danger ? palette.exp : palette.ink,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: danger ? palette.exp : palette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: TextStyle(
                                fontSize: 10,
                                color: palette.muted,
                              ),
                            ),
                          ],
                        ),
                ),
                Text(
                  tail,
                  style: TextStyle(
                    fontSize: 11,
                    color: highlight ? palette.brand : palette.muted,
                    fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right, size: 15, color: palette.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 解锁方式弹层里的一行：标题 + 说明 + 选中态。
class _UnlockMethodRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final AppPalette palette;
  final VoidCallback onTap;

  const _UnlockMethodRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = enabled ? palette.ink : palette.muted;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: palette.line.withValues(alpha: 0.7),
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: enabled ? AppColors.brand : palette.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      color: tint,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 10.5, color: palette.muted),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_rounded,
                size: 18,
                color: AppColors.brand,
              ),
          ],
        ),
      ),
    );
  }
}
