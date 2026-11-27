import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../dialogs/app_dialogs.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final categories = ref.watch(categoriesProvider).asData?.value ?? [];
    final themeMode = ref.watch(themeModeProvider);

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
                  icon: Icons.work_outline_rounded,
                  label: '货币',
                  tail: '人民币 ¥',
                  palette: palette,
                  onTap: () => _showCurrency(context),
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

class _SetItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tail;
  final AppPalette palette;
  final VoidCallback onTap;
  final bool danger;

  const _SetItem({
    required this.icon,
    required this.label,
    required this.tail,
    required this.palette,
    required this.onTap,
    this.danger = false,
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
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: danger ? palette.exp : palette.ink,
                    ),
                  ),
                ),
                Text(
                  tail,
                  style: TextStyle(fontSize: 11, color: palette.muted),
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
