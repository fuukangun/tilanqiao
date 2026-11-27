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
    final comparison = local.updatedAt.compareTo(item.updatedAt);
    if (comparison < 0) {
      categoryMap[item.id] = item;
    } else if (comparison == 0 && local.isDeleted && !item.isDeleted) {
      categoryMap[item.id] = item;
    }
  }

  final transactions = transactionMap.values.toList()
    ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  final categories = categoryMap.values.toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  return MergeResult(
    transactions: transactions,
    categories: categories,
    added: added,
    updated: updated,
    skipped: skipped,
  );
}
