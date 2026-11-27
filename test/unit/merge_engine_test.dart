import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/merge_engine.dart';
import 'package:tilanqiao/data/models.dart';

TransactionRecord tx({
  required String id,
  required String updatedAt,
  String? deletedAt,
  int amountCents = 1000,
}) {
  return TransactionRecord(
    id: id,
    type: 'expense',
    amountCents: amountCents,
    categoryId: 'exp_food',
    note: id,
    occurredAt: '2026-11-27T12:00:00+08:00',
    createdAt: '2026-11-27T12:00:00+08:00',
    updatedAt: updatedAt,
    deletedAt: deletedAt,
  );
}

CategoryRecord category(String id, String updatedAt) {
  return CategoryRecord(
    id: id,
    name: id,
    type: 'expense',
    icon: 'dots',
    color: '#888780',
    sortOrder: 1,
    createdAt: updatedAt,
    updatedAt: updatedAt,
  );
}

void main() {
  final local = [
    tx(id: 'a', updatedAt: '2026-11-27T10:00:00+08:00', amountCents: 1000),
    tx(id: 'b', updatedAt: '2026-11-27T11:00:00+08:00', amountCents: 2000),
  ];
  final localCategories = [category('exp_food', '2026-11-27T10:00:00+08:00')];

  test('新 ID 记录新增', () {
    final incoming = BackupData(
      categories: localCategories,
      transactions: [tx(id: 'c', updatedAt: '2026-11-27T12:00:00+08:00')],
      settings: {},
    );
    final result = mergeBackup(
      localTransactions: local,
      localCategories: localCategories,
      incoming: incoming,
    );
    expect(result.added, 1);
    expect(result.transactions.length, 3);
  });

  test('较新的修改覆盖本地，较旧的被跳过', () {
    final incoming = BackupData(
      categories: localCategories,
      transactions: [
        tx(id: 'a', updatedAt: '2026-11-27T12:00:00+08:00', amountCents: 3500),
        tx(id: 'b', updatedAt: '2026-11-27T09:00:00+08:00', amountCents: 9999),
      ],
      settings: {},
    );
    final result = mergeBackup(
      localTransactions: local,
      localCategories: localCategories,
      incoming: incoming,
    );
    expect(result.updated, 1);
    expect(result.skipped, 1);
    final a = result.transactions.firstWhere((item) => item.id == 'a');
    final b = result.transactions.firstWhere((item) => item.id == 'b');
    expect(a.amountCents, 3500);
    expect(b.amountCents, 2000);
  });

  test('相同备份重复导入是幂等的', () {
    final incoming = BackupData(
      categories: localCategories,
      transactions: local,
      settings: {},
    );
    final first = mergeBackup(
      localTransactions: local,
      localCategories: localCategories,
      incoming: incoming,
    );
    final second = mergeBackup(
      localTransactions: first.transactions,
      localCategories: first.categories,
      incoming: incoming,
    );
    expect(first.transactions.length, second.transactions.length);
    expect(second.added, 0);
    expect(second.updated, 0);
  });

  test('墓碑记录可正确同步删除状态', () {
    final incoming = BackupData(
      categories: localCategories,
      transactions: [
        tx(
          id: 'a',
          updatedAt: '2026-11-27T12:00:00+08:00',
          deletedAt: '2026-11-27T12:00:00+08:00',
        ),
      ],
      settings: {},
    );
    final result = mergeBackup(
      localTransactions: local,
      localCategories: localCategories,
      incoming: incoming,
    );
    final a = result.transactions.firstWhere((item) => item.id == 'a');
    expect(a.isDeleted, true);
  });
}
