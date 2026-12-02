import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/app_repository.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// P11 导出备份：只显示统计与文件名，不展开数据明细。
class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({super.key});

  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends ConsumerState<ExportPage> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await ref.read(repositoryProvider).exportBackup();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (fileName) => _snack('已生成备份文件 $fileName'),
      (error) => _snack(error),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final async = ref.watch(exportPreviewProvider);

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
                    '导出备份',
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
              child: async.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                error: (error, _) => EmptyState(message: '$error'),
                data: (result) {
                  if (result.isFail) {
                    return EmptyState(
                      icon: Icons.error_outline_rounded,
                      message: result.error ?? '统计失败',
                      actionLabel: '重试',
                      onAction: () => ref.invalidate(exportPreviewProvider),
                    );
                  }
                  final preview = result.data!;
                  return _buildBody(palette, preview);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(AppPalette palette, ExportPreview preview) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: palette.line, width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '即将导出',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _Stat(value: '${preview.categoryCount}', label: '个分类'),
                  const SizedBox(width: 14),
                  _Stat(value: '${preview.transactionCount}', label: '条流水'),
                  const SizedBox(width: 14),
                  _Stat(value: '${preview.monthCount}', label: '个月'),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(Icons.check_circle_outline_rounded,
                  size: 15, color: palette.inc),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '明文 JSON · 格式规范 v1 · 可直接查看和编辑',
                  style: TextStyle(fontSize: 11.5, color: palette.inc),
                ),
              ),
            ],
          ),
        ),
        Text(
          '备份包含全部分类（含自定义分类）与流水；本页只显示统计，不展开明细。',
          style: TextStyle(fontSize: 10, color: palette.muted, height: 1.6),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            color: palette.isDark
                ? const Color(0xFF232D3C)
                : const Color(0xFFF6F8FB),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            preview.fileName,
            style: TextStyle(
              fontSize: 11,
              color: palette.ink,
              letterSpacing: 0.1,
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _export,
          icon: Icon(Icons.file_download_outlined, size: 18),
          label: Text(_busy ? '正在生成…' : '保存到文件'),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'checksum · sha256:${_short(preview.checksum)}',
            style: TextStyle(fontSize: 10, color: palette.muted),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '换手机时，在新设备选择「导入备份」即可按 ID 合并去重。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10.5, color: palette.muted, height: 1.6),
        ),
      ],
    );
  }

  String _short(String checksum) {
    if (checksum.length <= 12) return checksum;
    return '${checksum.substring(0, 4)}…${checksum.substring(checksum.length - 4)}';
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
        const SizedBox(width: 3),
        Text(label,
            style: TextStyle(fontSize: 11, color: const Color(0xFF5F6B7C))),
      ],
    );
  }
}
