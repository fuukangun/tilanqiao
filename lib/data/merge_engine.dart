import '../core/constants.dart';
import 'models.dart';

class MergeResult {
  final List<TransactionRecord> transactions;
  final List<CategoryRecord> categories;
  final int added;
  final int updated;
  final int skipped;

  const MergeResult({
    required this.transactions,
    required this.categories,
    required this.added,
    required this.updated,
    required this.skipped,
  });
}

/// 判断本地记录是否仍是预设分类的「出厂状态」：名称、类型、图标、颜色、
/// 排序全部与 [presetCategories] 一致且未被删除。
///
/// 新装 App 时预设由 `_seedPresets()` 以安装时刻的 `updated_at` 写入，这个
/// 时间戳必然晚于任何历史备份。若合并只按 `updated_at` 比较，备份里对预设
/// 分类的排序（用户拖动过）与改名会被静默丢弃——表现为「导入后顺序还原不了」。
/// 出厂状态说明本机没有用户编辑，此时应让备份中的记录胜出。
bool _isPristinePreset(CategoryRecord local) {
  if (local.isDeleted) return false;
  for (final preset in presetCategories) {
    if (preset['id'] != local.id) continue;
    return local.type == preset['type'] &&
        local.name == preset['name'] &&
        local.icon == preset['icon'] &&
        local.color == preset['color'] &&
        local.sortOrder == preset['sortOrder'];
  }
  return false;
}

/// 分类排序：`sortOrder` 唯一时行为确定；出现重复值时用创建时间与 ID 兜底，
/// 避免 Dart 的不稳定排序让同一份数据每次写库顺序不同。
int _compareCategories(CategoryRecord a, CategoryRecord b) {
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;
  final byCreated = a.createdAt.compareTo(b.createdAt);
  if (byCreated != 0) return byCreated;
  return a.id.compareTo(b.id);
}

MergeResult mergeBackup({
  required List<TransactionRecord> localTransactions,
  required List<CategoryRecord> localCategories,
  required BackupData incoming,
}) {
  final transactionMap = <String, TransactionRecord>{
    for (final item in localTransactions) item.id: item,
  };
  final categoryMap = <String, CategoryRecord>{
    for (final item in localCategories) item.id: item,
  };

  var added = 0;
  var updated = 0;
  var skipped = 0;

  for (final item in incoming.transactions) {
    final local = transactionMap[item.id];
    if (local == null) {
      transactionMap[item.id] = item;
      added++;
      continue;
    }
    final comparison = local.updatedAt.compareTo(item.updatedAt);
    if (comparison < 0) {
      transactionMap[item.id] = item;
      updated++;
    } else if (comparison == 0 && local.isDeleted && !item.isDeleted) {
      transactionMap[item.id] = item;
      updated++;
    } else {
      skipped++;
    }
  }

  for (final item in incoming.categories) {
    final local = categoryMap[item.id];
    if (local == null) {
      categoryMap[item.id] = item;
      continue;
    }
    // 本机仍是出厂预设，视为没有用户编辑，直接接受备份中的版本（含排序）。
    if (!item.isDeleted && _isPristinePreset(local)) {
      categoryMap[item.id] = item;
      continue;
    }
    final comparison = local.updatedAt.compareTo(item.updatedAt);
    if (comparison < 0) {
      categoryMap[item.id] = item;
    } else if (comparison == 0 && local.isDeleted && !item.isDeleted) {
      categoryMap[item.id] = item;
    }
  }

  final transactions = transactionMap.values.toList()
    ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  final categories = categoryMap.values.toList()..sort(_compareCategories);

  return MergeResult(
    transactions: transactions,
    categories: categories,
    added: added,
    updated: updated,
    skipped: skipped,
  );
}
