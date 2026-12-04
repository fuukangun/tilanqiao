import 'dart:io';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/result.dart';
import 'backup_codec.dart';
import 'database.dart';
import 'file_service.dart';
import 'merge_engine.dart';
import 'models.dart';

/// 导入前的校验与合并预览结果，供 P12 展示「校验通过 + 合并预览」。
class BackupPreview {
  final String fileName;
  final int fileSize;
  final String exportedAt;
  final int categoryCount;
  final int transactionCount;
  final int added;
  final int updated;
  final int unchanged;
  final BackupFile backup;
  final BackupData localData;

  const BackupPreview({
    required this.fileName,
    required this.fileSize,
    required this.exportedAt,
    required this.categoryCount,
    required this.transactionCount,
    required this.added,
    required this.updated,
    required this.unchanged,
    required this.backup,
    required this.localData,
  });
}

/// 导出前的统计预览，供 P11 展示「即将导出」，不展开数据明细。
class ExportPreview {
  final int categoryCount;
  final int transactionCount;
  final int monthCount;
  final String fileName;
  final String checksum;

  const ExportPreview({
    required this.categoryCount,
    required this.transactionCount,
    required this.monthCount,
    required this.fileName,
    required this.checksum,
  });
}

class AppRepository {
  AppRepository({AppDatabase? database, FileService? fileService})
      : _db = database ?? AppDatabase.instance,
        _fileService = fileService ?? FileService();

  final AppDatabase _db;
  final FileService _fileService;

  Future<List<TransactionRecord>> transactions({
    String? type,
    List<String>? categoryIds,
    String? fromIso,
    String? toIso,
    String? keyword,
  }) {
    return _db.queryTransactions(
      type: type,
      categoryIds: categoryIds,
      fromIso: fromIso,
      toIso: toIso,
      keyword: keyword,
    );
  }

  Future<TransactionRecord?> transactionById(String id) =>
      _db.transactionById(id);

  Future<List<CategoryRecord>> categories({String? type}) =>
      _db.queryCategories(type: type);

  Future<Map<String, int>> categoryUsageCounts() => _db.categoryUsageCounts();

  Future<void> addTransaction(TransactionRecord transaction) =>
      _db.insertTransaction(transaction);

  Future<void> updateTransaction(TransactionRecord transaction) =>
      _db.updateTransaction(transaction);

  Future<void> deleteTransaction(String id) => _db.softDeleteTransaction(id);

  Future<void> saveCategory(CategoryRecord category) =>
      _db.saveCategory(category);

  /// 删除分类；分类下仍有流水时不做任何改动并返回 `false`。
  Future<bool> deleteCategory(String id) => _db.softDeleteCategory(id);

  Future<void> updateSortOrders(Map<String, int> orders) =>
      _db.updateSortOrders(orders);

  Future<String> getTheme() async => await _db.getMeta('theme') ?? 'system';

  Future<void> setTheme(String value) => _db.setMeta('theme', value);

  /// 首页「把橘座放到桌面」引导条是否已被用户关掉。
  ///
  /// 只存 `'1'`，缺省即「没关过」——不存 `'0'`，避免多一个「写了但没意义」的状态。
  Future<bool> widgetHintDismissed() async =>
      await _db.getMeta(petWidgetHintDismissedKey) == '1';

  Future<void> dismissWidgetHint() =>
      _db.setMeta(petWidgetHintDismissedKey, '1');

  /// 桌面小组件是否展示金额。**缺省视为展示**（用 `!= '0'` 而不是 `== '1'`），
  /// 这样老用户升级后不需要任何迁移，第一次读就是「显示」。
  Future<bool> widgetShowAmount() async =>
      await _db.getMeta(widgetShowAmountKey) != '0';

  Future<void> setWidgetShowAmount(bool value) =>
      _db.setMeta(widgetShowAmountKey, value ? '1' : '0');

  // -------------------------------------------------------------------------
  // 月度预算
  // -------------------------------------------------------------------------

  Future<MonthBudget?> monthBudget(String monthKey) =>
      _db.getMonthBudget(monthKey);

  Future<List<MonthBudget>> allMonthBudgets() => _db.allMonthBudgets();

  Future<List<MonthBudget>> monthBudgetsBetween(String from, String to) =>
      _db.monthBudgetsBetween(from, to);

  Future<void> setMonthBudget(String monthKey, int amountCents) =>
      _db.setMonthBudget(monthKey, amountCents);

  Future<void> clearMonthBudget(String monthKey) =>
      _db.clearMonthBudget(monthKey);

  Future<int?> getDefaultBudgetCents() => _db.getDefaultBudgetCents();

  /// 保存默认预算，返回是否顺带生成了当月快照。
  Future<bool> saveDefaultBudget(int? cents) => _db.saveDefaultBudget(cents);

  Future<void> clearDefaultBudget() => _db.clearDefaultBudget();

  Future<bool> ensureMonthBudget(String monthKey) =>
      _db.ensureMonthBudget(monthKey);

  /// 导出用的 settings 段：主题 + 预算三字段。
  Future<Map<String, dynamic>> _settingsForBackup() async {
    final budgets = await _db.allMonthBudgets();
    return {
      'theme': await getTheme(),
      'defaultBudgetCents': await _db.getDefaultBudgetCents(),
      'budgets': {
        for (final b in budgets)
          if (!b.isCleared && b.amountCents > 0) b.monthKey: b.amountCents,
      },
      'clearedBudgetMonths': [
        for (final b in budgets)
          if (b.isCleared) b.monthKey,
      ],
    };
  }

  Future<void> clearAll() => _db.clearAll();

  /// 导出前预览：统计分类数、流水数、月份数与文件名、checksum（不写文件）。
  Future<AppResult<ExportPreview>> previewExport() async {
    try {
      final now = DateTime.now();
      final categories = await _db.allCategoriesForBackup();
      final transactions = await _db.allTransactionsForBackup();
      final backup = buildBackupFile(
        data: BackupData(
          categories: categories,
          transactions: transactions,
          settings: await _settingsForBackup(),
        ),
        appVersion: appVersion,
        now: now,
      );
      final months = <String>{
        for (final item in transactions) item.occurredAt.substring(0, 7),
      };
      return AppResult.ok(ExportPreview(
        categoryCount: categories.where((e) => !e.isDeleted).length,
        transactionCount: transactions.where((e) => !e.isDeleted).length,
        monthCount: months.length,
        fileName: buildBackupFileName(now),
        checksum: backup.checksum,
      ));
    } catch (e) {
      return AppResult.fail('统计失败：$e');
    }
  }

  /// 导出备份：写临时文件后调起系统分享。
  Future<AppResult<String>> exportBackup() async {
    try {
      final now = DateTime.now();
      final data = BackupData(
        categories: await _db.allCategoriesForBackup(),
        transactions: await _db.allTransactionsForBackup(),
        settings: await _settingsForBackup(),
      );
      final backup = buildBackupFile(
        data: data,
        appVersion: appVersion,
        now: now,
      );
      final fileName = buildBackupFileName(now);
      final file = await _fileService.writeTempBackup(
        fileName,
        encodeBackup(backup),
      );
      await _fileService.shareFile(file, subject: '提篮桥备份文件');
      await _db.setMeta('last_export_at', toIsoWithOffset(now));
      return AppResult.ok(fileName);
    } catch (e) {
      return AppResult.fail('导出失败：$e');
    }
  }

  /// 选择文件并完成格式 / 版本 / checksum 校验，返回合并预览（不写库）。
  Future<AppResult<BackupPreview>> pickAndValidateBackup() async {
    try {
      final file = await _fileService.pickJsonFile();
      if (file == null) return AppResult.fail('未选择文件');

      final content = await file.readAsString();
      final backup = tryDecodeBackup(content);
      if (backup == null) return AppResult.fail('文件不是合法的提篮桥备份 JSON');
      if (backup.format != backupFormat) return AppResult.fail('备份格式不匹配');
      if (backup.schemaVersion > backupSchemaVersion) {
        return AppResult.fail('备份版本较新，请升级 App 后重试');
      }
      if (!verifyChecksum(backup)) {
        return AppResult.fail('校验和不匹配，文件可能已损坏或被改动');
      }

      final localData = BackupData(
        categories: await _db.allCategoriesForBackup(),
        transactions: await _db.allTransactionsForBackup(),
        settings: await _settingsForBackup(),
      );
      final merged = mergeBackup(
        localTransactions: localData.transactions,
        localCategories: localData.categories,
        incoming: backup.data,
      );

      final incomingIds = backup.data.transactions.map((e) => e.id).toSet();
      final unchanged = incomingIds.length - merged.added - merged.updated;

      return AppResult.ok(BackupPreview(
        fileName: file.uri.pathSegments.isNotEmpty
            ? file.uri.pathSegments.last
            : file.path.split(Platform.pathSeparator).last,
        fileSize: await file.length(),
        exportedAt: backup.exportedAt,
        categoryCount: backup.data.categories.length,
        transactionCount: backup.data.transactions.length,
        added: merged.added,
        updated: merged.updated,
        unchanged: unchanged < 0 ? 0 : unchanged,
        backup: backup,
        localData: localData,
      ));
    } catch (e) {
      return AppResult.fail('读取备份失败：$e');
    }
  }

  /// 用户确认后执行导入：先落临时备份，再按 ID 合并写库。
  Future<AppResult<MergeResult>> applyImport(BackupPreview preview) async {
    try {
      final tempBackup = buildBackupFile(
        data: preview.localData,
        appVersion: appVersion,
      );
      await _fileService.writeTempBackup(
        'before-import-${buildBackupFileName(DateTime.now())}',
        encodeBackup(tempBackup),
      );

      final result = mergeBackup(
        localTransactions: preview.localData.transactions,
        localCategories: preview.localData.categories,
        incoming: preview.backup.data,
      );
      await _db.replaceAllFromBackup(
        transactions: result.transactions,
        categories: result.categories,
      );
      await _applyBudgetSettings(preview.backup.data.settings);
      return AppResult.ok(result);
    } catch (e) {
      return AppResult.fail('导入失败：$e');
    }
  }

  /// 导入预算三字段。
  ///
  /// 旧备份（不含这三个字段）一律跳过，保留本地默认预算与所有月份状态，
  /// 避免「导入一份没带预算的备份把本地预算清空」。
  Future<void> _applyBudgetSettings(Map<String, dynamic> settings) async {
    final hasAny = settings.containsKey('defaultBudgetCents') ||
        settings.containsKey('budgets') ||
        settings.containsKey('clearedBudgetMonths');
    if (!hasAny) return;

    final rawDefault = settings['defaultBudgetCents'];
    final defaultCents = rawDefault is num ? rawDefault.toInt() : null;

    final budgets = <String, int>{};
    final rawBudgets = settings['budgets'];
    if (rawBudgets is Map) {
      for (final entry in rawBudgets.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String || value is! num) continue;
        budgets[key] = value.toInt();
      }
    }

    final cleared = <String>[];
    final rawCleared = settings['clearedBudgetMonths'];
    if (rawCleared is List) {
      for (final item in rawCleared) {
        if (item is String) cleared.add(item);
      }
    }

    await _db.applyBudgetsFromBackup(
      defaultCents: defaultCents,
      budgets: budgets,
      clearedMonths: cleared,
    );
  }
}
