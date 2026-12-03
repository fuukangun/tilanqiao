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

  group('预设分类与备份中的排序', () {
    // 导出时刻：用户已把「红包」拖到「其他」之前。
    const exportAt = '2026-12-02T22:11:06.925346+08:00';
    // 安装时刻：新装 App 时预设被播种，时间戳晚于备份。
    const installAt = '2026-12-03T08:00:00.000000+08:00';

    CategoryRecord cat({
      required String id,
      required String name,
      required int sortOrder,
      required String updatedAt,
      String icon = 'dots',
      String color = '#888780',
      String? deletedAt,
    }) {
      return CategoryRecord(
        id: id,
        name: name,
        type: 'expense',
        icon: icon,
        color: color,
        sortOrder: sortOrder,
        createdAt: updatedAt,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
      );
    }

    test('全新安装后导入：预设分类应接受备份中的排序', () {
      final localPresets = [
        cat(
          id: 'exp_hotel',
          name: '酒店',
          icon: 'bed',
          color: '#D4537E',
          sortOrder: 7,
          updatedAt: installAt,
        ),
        cat(id: 'exp_other', name: '其他', sortOrder: 8, updatedAt: installAt),
      ];
      final incoming = BackupData(
        categories: [
          cat(
            id: 'exp_hotel',
            name: '酒店',
            icon: 'bed',
            color: '#D4537E',
            sortOrder: 7,
            updatedAt: exportAt,
          ),
          cat(
            id: 'exp_1796220664281566',
            name: '红包',
            sortOrder: 8,
            updatedAt: exportAt,
          ),
          cat(id: 'exp_other', name: '其他', sortOrder: 9, updatedAt: exportAt),
        ],
        transactions: const [],
        settings: const {},
      );

      final result = mergeBackup(
        localTransactions: const [],
        localCategories: localPresets,
        incoming: incoming,
      );

      final other =
          result.categories.firstWhere((item) => item.id == 'exp_other');
      expect(other.sortOrder, 9, reason: '备份里「其他」已排到「红包」之后');
      final ids = result.categories.map((item) => item.id).toList();
      expect(
        ids.indexOf('exp_1796220664281566') < ids.indexOf('exp_other'),
        isTrue,
        reason: '「红包」应排在「其他」之前',
      );
    });

    test('本机改过的预设分类不被较旧的备份覆盖', () {
      final localCategories = [
        cat(
          id: 'exp_other',
          name: '其他支出',
          sortOrder: 9,
          updatedAt: '2026-12-03T09:00:00.000000+08:00',
        ),
      ];
      final incoming = BackupData(
        categories: [
          cat(id: 'exp_other', name: '其他', sortOrder: 8, updatedAt: exportAt),
        ],
        transactions: const [],
        settings: const {},
      );

      final result = mergeBackup(
        localTransactions: const [],
        localCategories: localCategories,
        incoming: incoming,
      );

      final other =
          result.categories.firstWhere((item) => item.id == 'exp_other');
      expect(other.name, '其他支出');
      expect(other.sortOrder, 9);
    });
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
