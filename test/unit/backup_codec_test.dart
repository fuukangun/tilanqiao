import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/data/backup_codec.dart';
import 'package:tilanqiao/data/models.dart';

CategoryRecord _customCategory() => CategoryRecord(
      id: 'exp_1796220000123456',
      name: '宠物',
      type: 'expense',
      icon: 'dots',
      color: '#888780',
      sortOrder: 9,
      createdAt: '2026-12-02T21:00:00.000+08:00',
      updatedAt: '2026-12-02T21:00:00.000+08:00',
    );

TransactionRecord _transaction() => TransactionRecord(
      id: 'tx_1',
      type: 'expense',
      amountCents: 12800,
      categoryId: 'exp_1796220000123456',
      note: '猫粮',
      occurredAt: '2026-12-02T20:00:00.000+08:00',
      createdAt: '2026-12-02T20:00:00.000+08:00',
      updatedAt: '2026-12-02T20:00:00.000+08:00',
    );

void main() {
  group('导出备份包含分类', () {
    test('自定义分类写入 data.categories', () {
      final backup = buildBackupFile(
        data: BackupData(
          categories: [_customCategory()],
          transactions: [_transaction()],
          settings: const {'theme': 'system'},
        ),
        appVersion: '1.1.0',
        now: DateTime(2026, 12, 2, 22, 0),
      );

      final json = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
      final data = json['data'] as Map<String, dynamic>;
      final categories = data['categories'] as List;

      expect(categories, hasLength(1));
      final category = categories.first as Map<String, dynamic>;
      expect(category['id'], 'exp_1796220000123456');
      expect(category['name'], '宠物');
      expect(category['type'], 'expense');
      expect(category['sortOrder'], 9);
    });

    test('流水引用的分类 ID 能在同一份备份里找到', () {
      final backup = buildBackupFile(
        data: BackupData(
          categories: [_customCategory()],
          transactions: [_transaction()],
          settings: const {},
        ),
        appVersion: '1.1.0',
        now: DateTime(2026, 12, 2, 22, 0),
      );

      final decoded = tryDecodeBackup(encodeBackup(backup))!;
      final ids = decoded.data.categories.map((e) => e.id).toSet();
      for (final transaction in decoded.data.transactions) {
        expect(ids, contains(transaction.categoryId));
      }
    });

    test('分类字段可无损往返，checksum 仍然有效', () {
      final backup = buildBackupFile(
        data: BackupData(
          categories: [_customCategory()],
          transactions: [_transaction()],
          settings: const {},
        ),
        appVersion: '1.1.0',
        now: DateTime(2026, 12, 2, 22, 0),
      );

      final decoded = tryDecodeBackup(encodeBackup(backup))!;
      expect(verifyChecksum(decoded), isTrue);
      final category = decoded.data.categories.single;
      expect(category.id, 'exp_1796220000123456');
      expect(category.name, '宠物');
      expect(category.icon, 'dots');
      expect(category.color, '#888780');
      expect(category.deletedAt, isNull);
    });
  });
}
