import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// P15 关于与隐私：版本信息、隐私说明与备份格式入口。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  Future<void> _showBackupSpec(BuildContext context) async {
    final palette = AppPalette.of(context);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheet)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              const SheetHeader(title: '备份格式规范 v1'),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _spec(
                        palette,
                        '顶层字段',
                        'format / schemaVersion / appVersion / '
                            'exportedAt / currency / device / data / checksum'),
                    _spec(palette, 'format', '固定为 $backupFormat'),
                    _spec(palette, 'schemaVersion', '当前为 $backupSchemaVersion'),
                    _spec(palette, 'currency', '固定为 $currencyCode'),
                    _spec(
                        palette,
                        'data.categories',
                        '分类数组，含 id / name / type / '
                            'icon / color / sortOrder / 时间戳'),
                    _spec(
                        palette,
                        'data.transactions',
                        '流水数组，金额以整数「分」存储，'
                            'occurredAt 为带时区偏移的 ISO 8601'),
                    _spec(
                        palette, 'checksum', '对 data 递归排序键后压缩 JSON 计算 SHA-256'),
                    _spec(
                        palette,
                        '合并规则',
                        '按 id 合并去重，以 updatedAt 较新者为准；'
                            'deletedAt 用于墓碑合并'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _spec(AppPalette palette, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(fontSize: 11, color: palette.muted, height: 1.6),
          ),
        ],
      ),
    );
  }

  Future<void> _showBuildInfo(BuildContext context) async {
    await _showConfirmDialog(
      context,
      '构建信息',
      '版本 $appVersion\nschema v$backupSchemaVersion\nFlutter · Android arm64',
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: ScreenHead(
                leading: SquareIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  semanticLabel: '返回',
                  onTap: () => context.pop(),
                ),
                title: Center(
                  child: Text(
                    '关于与隐私',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
                trailing: const SizedBox(width: 32),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  const SizedBox(height: 14),
                  Center(
                    child: GestureDetector(
                      onLongPress: () => _showBuildInfo(context),
                      child: Column(
                        children: [
                          const AppLogo(size: 52),
                          const SizedBox(height: 10),
                          Text(
                            appName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '版本 $appVersion · $releaseDate',
                            style:
                                TextStyle(fontSize: 11, color: palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _item(
                    palette,
                    icon: Icons.shield_outlined,
                    label: '隐私说明',
                    tail: '纯本地运行',
                    onTap: () => _showConfirmDialog(
                      context,
                      '隐私说明',
                      '应用不联网、不上传、不采集任何数据。'
                          '所有账目仅保存在本机 App 私有目录，'
                          '卸载应用会一并删除，请定期导出备份。',
                    ),
                  ),
                  _item(
                    palette,
                    icon: Icons.folder_outlined,
                    label: '数据位置',
                    tail: 'App 私有目录',
                    onTap: () => _showConfirmDialog(
                      context,
                      '数据位置',
                      '数据库文件 tilanqiao.db 保存在应用私有目录，'
                          '其他应用无法访问。备份文件由你选择保存位置。',
                    ),
                  ),
                  _item(
                    palette,
                    icon: Icons.insert_drive_file_outlined,
                    label: '备份格式规范',
                    tail: 'JSON v1',
                    onTap: () => _showBackupSpec(context),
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
                                '你的数据只属于你',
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
                                '应用不联网、不上传、不采集。换手机时通过导出文件迁移。',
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
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      '长按版本号可查看构建信息',
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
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

  Widget _item(
    AppPalette palette, {
    required IconData icon,
    required String label,
    required String tail,
    required VoidCallback onTap,
  }) {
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
                Icon(icon, size: 17, color: const Color(0xFF66738A)),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 13, color: palette.ink),
                  ),
                ),
                Text(tail,
                    style: TextStyle(fontSize: 11, color: palette.muted)),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right, size: 15, color: palette.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showConfirmDialog(
    BuildContext context,
    String title,
    String message,
  ) async {
    final palette = AppPalette.of(context);
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        title: Text(title, style: const TextStyle(fontSize: 15)),
        content: Text(
          message,
          style: TextStyle(fontSize: 12, color: palette.muted, height: 1.65),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}
