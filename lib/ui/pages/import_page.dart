import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatters.dart';
import '../../data/app_repository.dart';
import '../../data/merge_engine.dart';
import '../../state/app_providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// P12 导入备份：选择文件 → 校验 → 合并预览 → 确认导入。
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key});

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  BackupPreview? _preview;
  MergeResult? _result;
  String? _error;
  bool _busy = false;

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    final result = await ref.read(repositoryProvider).pickAndValidateBackup();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.isOk) {
        _preview = result.data;
      } else {
        _preview = null;
        final message = result.error ?? '读取失败';
        _error = message == '未选择文件' ? null : message;
      }
    });
  }

  Future<void> _apply() async {
    final preview = _preview;
    if (preview == null || _busy) return;
    setState(() => _busy = true);
    final result = await ref.read(repositoryProvider).applyImport(preview);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.isOk) {
        _result = result.data;
      } else {
        _error = result.error;
      }
    });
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
                    '导入备份',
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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (_error != null) _errorCard(palette, _error!),
                  if (_result != null)
                    _resultView(palette, _result!)
                  else if (_preview != null)
                    ..._previewView(palette, _preview!)
                  else
                    _pickView(palette),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pickView(AppPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: palette.line, width: 0.5),
          ),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.insert_drive_file_outlined,
                  size: 22,
                  color: AppColors.brand,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '选择提篮桥备份文件',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '仅支持 .json 格式，导入前会先校验格式与 checksum。',
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 11, color: palette.muted, height: 1.6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _pick,
          icon: const Icon(Icons.folder_open_rounded, size: 18),
          label: Text(_busy ? '读取中…' : '选择文件'),
        ),
        const SizedBox(height: 8),
        Text(
          '导入按流水 ID 合并去重，本机已有数据不会被覆盖。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10.5, color: palette.muted, height: 1.6),
        ),
      ],
    );
  }

  List<Widget> _previewView(AppPalette palette, BackupPreview preview) {
    return [
      Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: palette.line, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.brandSoft,
                borderRadius: BorderRadius.circular(AppRadius.tile),
              ),
              child: const Icon(
                Icons.insert_drive_file_outlined,
                size: 18,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preview.fileName,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_fileSize(preview.fileSize)} · ${_exportedAt(preview.exportedAt)}',
                    style: TextStyle(fontSize: 10, color: palette.muted),
                  ),
                ],
              ),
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
                '格式与 checksum 校验通过 · schema v1',
                style: TextStyle(fontSize: 11.5, color: palette.inc),
              ),
            ),
          ],
        ),
      ),
      SectionTitle('合并预览', padding: const EdgeInsets.only(top: 4, bottom: 8)),
      Row(
        children: [
          _ResultCell(
              value: '${preview.added}', label: '新增流水', color: palette.inc),
          const SizedBox(width: 8),
          _ResultCell(
            value: '${preview.updated}',
            label: '更新流水',
            color: AppColors.brand,
          ),
          const SizedBox(width: 8),
          _ResultCell(
            value: '${preview.unchanged}',
            label: '保持不变',
            color: palette.muted,
          ),
        ],
      ),
      Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 14,
              height: 14,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: AppColors.brand,
                shape: BoxShape.circle,
                border: Border.all(color: palette.card, width: 2.5),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '合并去重',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '按流水 ID 合并，保留本机已有数据',
                    style: TextStyle(fontSize: 10, color: palette.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _busy ? null : _apply,
        child: Text(_busy ? '导入中…' : '确认导入'),
      ),
      const SizedBox(height: 8),
      Text(
        '导入前已自动生成当前数据的临时备份，可回滚。',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 10.5, color: palette.muted, height: 1.6),
      ),
    ];
  }

  Widget _resultView(AppPalette palette, MergeResult result) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.incBg,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(Icons.check_rounded, size: 24, color: palette.inc),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '导入完成',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '数据已按 ID 合并，列表与报表已刷新。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: palette.muted),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _ResultCell(
                value: '${result.added}', label: '新增流水', color: palette.inc),
            const SizedBox(width: 8),
            _ResultCell(
              value: '${result.updated}',
              label: '更新流水',
              color: AppColors.brand,
            ),
            const SizedBox(width: 8),
            _ResultCell(
              value: '${result.skipped}',
              label: '跳过',
              color: palette.muted,
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => context.pop(),
          child: const Text('完成'),
        ),
      ],
    );
  }

  Widget _errorCard(AppPalette palette, String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.expBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 16, color: palette.exp),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style:
                  TextStyle(fontSize: 11.5, color: palette.exp, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }

  String _fileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  String _exportedAt(String iso) {
    if (iso.isEmpty) return '未知导出时间';
    return formatIsoSecond(iso);
  }
}

class _ResultCell extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _ResultCell({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 10, color: palette.muted)),
          ],
        ),
      ),
    );
  }
}
