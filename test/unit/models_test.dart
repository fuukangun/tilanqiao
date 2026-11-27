import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/constants.dart';
import 'package:tilanqiao/data/models.dart';

/// 回归测试：数据库列名是 snake_case，模型 JSON 是 camelCase。
/// 曾因为用 fromJson 解析 SQLite 行导致金额为 null、整页抛异常变灰。
void main() {
  group('流水行映射', () {
    final row = <String, dynamic>{
      'id': 'tx-1',
      'type': 'expense',
      'amount_cents': 3500,
      'category_id': 'exp_food',
      'note': '午餐',
      'occurred_at': '2026-11-27T12:30:00.000+08:00',
      'created_at': '2026-11-27T12:31:02.000+08:00',
      'updated_at': '2026-11-27T12:31:02.000+08:00',
      'deleted_at': null,
    };

    test('fromRow 正确读取 snake_case 列', () {
      final record = TransactionRecord.fromRow(row);

      expect(record.id, 'tx-1');
      expect(record.type, 'expense');
      expect(record.amountCents, 3500);
      expect(record.categoryId, 'exp_food');
      expect(record.note, '午餐');
      expect(record.occurredAt, '2026-11-27T12:30:00.000+08:00');
      expect(record.isDeleted, isFalse);
    });

    test('fromRow 也兼容 camelCase 键', () {
      final record = TransactionRecord.fromRow({
        'id': 'tx-2',
        'type': 'income',
        'amountCents': 1280000,
        'categoryId': 'inc_salary',
        'note': null,
        'occurredAt': '2026-11-05T10:00:00.000+08:00',
        'createdAt': '2026-11-05T10:00:00.000+08:00',
        'updatedAt': '2026-11-05T10:00:00.000+08:00',
      });

      expect(record.amountCents, 1280000);
      expect(record.categoryId, 'inc_salary');
      expect(record.note, isNull);
    });

    test('fromRow 保留软删除标记', () {
      final record = TransactionRecord.fromRow({
        ...row,
        'deleted_at': '2026-11-28T09:00:00.000+08:00',
      });

      expect(record.isDeleted, isTrue);
    });
  });

  group('分类行映射', () {
    test('fromRow 正确读取排序与时间戳', () {
      final category = CategoryRecord.fromRow({
        'id': 'exp_food',
        'name': '餐饮',
        'type': 'expense',
        'icon': 'restaurant',
        'color': '#E24B4A',
        'sort_order': 3,
        'created_at': '2026-11-01T00:00:00.000+08:00',
        'updated_at': '2026-11-01T00:00:00.000+08:00',
        'deleted_at': null,
      });

      expect(category.name, '餐饮');
      expect(category.icon, 'restaurant');
      expect(category.color, '#E24B4A');
      expect(category.sortOrder, 3);
      expect(category.isDeleted, isFalse);
    });
  });

  group('备份 JSON 映射', () {
    test('fromJson 使用 camelCase 字段', () {
      final record = TransactionRecord.fromJson({
        'id': 'tx-3',
        'type': 'expense',
        'amountCents': 600,
        'categoryId': 'exp_transport',
        'note': null,
        'occurredAt': '2026-11-04T08:12:00.000+08:00',
        'createdAt': '2026-11-04T08:12:00.000+08:00',
        'updatedAt': '2026-11-04T08:12:00.000+08:00',
        'deletedAt': null,
      });

      expect(record.amountCents, 600);
      expect(record.toJson()['amountCents'], 600);
    });
  });

  // 预设分类与视觉稿 P02 的记一笔网格保持一致，
  // 防止被 PRD 第 4 章的 11 项口径改回去。
  group('预设分类', () {
    test('支出 8 项，顺序与视觉稿一致', () {
      final expense =
          presetCategories.where((c) => c['type'] == typeExpense).toList();
      expect(expense.map((c) => c['name']).toList(), [
        '餐饮',
        '交通',
        '购物',
        '居住',
        '娱乐',
        '医疗',
        '酒店',
        '其他',
      ]);
    });

    test('收入 7 项，「其他」末位', () {
      final income =
          presetCategories.where((c) => c['type'] == typeIncome).toList();
      expect(income.length, 7);
      expect(income.last['name'], '其他');
    });

    test('已下线分类不在预设列表中', () {
      final ids = presetCategories.map((c) => c['id']).toSet();
      for (final id in retiredPresetCategoryIds) {
        expect(ids.contains(id), isFalse);
      }
    });

    test('分类 id 唯一', () {
      final ids = presetCategories.map((c) => c['id']).toList();
      expect(ids.toSet().length, ids.length);
    });
  });
}
