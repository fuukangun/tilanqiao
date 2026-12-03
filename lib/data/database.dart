import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import 'models.dart';

/// 数据库变更通知器。
///
/// 任何写操作完成后调用 [bump]，订阅方（Riverpod Provider）据此重新查询，
/// 避免出现「改了数据但页面没刷新」的问题。
class DbChangeNotifier extends ChangeNotifier {
  void bump() => notifyListeners();
}

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  final DbChangeNotifier changes = DbChangeNotifier();

  Database? _database;
  Database get db => _database!;

  Future<void> init() async {
    if (_database != null) return;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'tilanqiao.db');
    _database = await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
    );
    await _seedPresets();
  }

  Future<void> _onCreate(Database database, int version) async {
    await database.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        amount_cents INTEGER NOT NULL,
        category_id TEXT NOT NULL,
        note TEXT,
        occurred_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');
    await database.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon TEXT NOT NULL,
        color TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');
    await database.execute('''
      CREATE TABLE app_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await database.execute(
        'CREATE INDEX idx_transactions_occurred ON transactions(occurred_at)');
    await database.execute(
        'CREATE INDEX idx_transactions_category ON transactions(category_id)');
    await database
        .execute('CREATE INDEX idx_transactions_type ON transactions(type)');
    await database.execute(
        'CREATE INDEX idx_transactions_deleted ON transactions(deleted_at)');
    await _createBudgetsTable(database);
  }

  /// 月度预算表（v2 新增）。`month_key` 为定长 `yyyy-MM` 主键，
  /// 字典序与时间序一致，范围查询直接走主键索引。
  Future<void> _createBudgetsTable(Database database) async {
    await database.execute('''
      CREATE TABLE monthly_budgets (
        month_key    TEXT PRIMARY KEY,
        amount_cents INTEGER NOT NULL,
        source       TEXT NOT NULL,
        created_at   TEXT NOT NULL,
        updated_at   TEXT NOT NULL
      )
    ''');
  }

  /// 迁移只建新表，不触碰既有表；预算数据由用户后续设置产生。
  Future<void> _onUpgrade(
      Database database, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createBudgetsTable(database);
    }
  }

  Future<void> _seedPresets() async {
    final now = nowIso();
    for (final c in presetCategories) {
      await db.insert(
        'categories',
        {
          'id': c['id'],
          'name': c['name'],
          'type': c['type'],
          'icon': c['icon'],
          'color': c['color'],
          'sort_order': c['sortOrder'],
          'created_at': now,
          'updated_at': now,
          'deleted_at': null,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await _retireRemovedPresets(now);
    await setMeta('schema_version', '2');
  }

  /// 下线的预设分类（教育 / 人情 / 旅行）：未被流水引用时软删除，
  /// 已有流水引用则保留，避免历史数据出现「已删除分类」。
  Future<void> _retireRemovedPresets(String now) async {
    for (final id in retiredPresetCategoryIds) {
      await db.rawUpdate(
        'UPDATE categories SET deleted_at = ?, updated_at = ? '
        'WHERE id = ? AND deleted_at IS NULL '
        'AND NOT EXISTS (SELECT 1 FROM transactions '
        'WHERE category_id = categories.id AND deleted_at IS NULL)',
        [now, now, id],
      );
    }
  }

  Map<String, dynamic> _transactionMap(TransactionRecord t) => {
        'id': t.id,
        'type': t.type,
        'amount_cents': t.amountCents,
        'category_id': t.categoryId,
        'note': t.note,
        'occurred_at': t.occurredAt,
        'created_at': t.createdAt,
        'updated_at': t.updatedAt,
        'deleted_at': t.deletedAt,
      };

  Map<String, dynamic> _categoryMap(CategoryRecord c) => {
        'id': c.id,
        'name': c.name,
        'type': c.type,
        'icon': c.icon,
        'color': c.color,
        'sort_order': c.sortOrder,
        'created_at': c.createdAt,
        'updated_at': c.updatedAt,
        'deleted_at': c.deletedAt,
      };

  /// 使用 SQLite 的 datetime() 归一化带时区偏移的 ISO 字符串，
  /// 保证跨时区导入的数据也能正确排序与比较。
  Future<List<TransactionRecord>> queryTransactions({
    String? type,
    List<String>? categoryIds,
    String? fromIso,
    String? toIso,
    String? keyword,
    bool includeDeleted = false,
  }) async {
    final where = <String>[];
    final args = <dynamic>[];

    if (!includeDeleted) where.add('deleted_at IS NULL');
    if (type != null && type.isNotEmpty) {
      where.add('type = ?');
      args.add(type);
    }
    if (categoryIds != null && categoryIds.isNotEmpty) {
      where.add(
          'category_id IN (${List.filled(categoryIds.length, '?').join(',')})');
      args.addAll(categoryIds);
    }
    if (fromIso != null) {
      where.add('datetime(occurred_at) >= datetime(?)');
      args.add(fromIso);
    }
    if (toIso != null) {
      where.add('datetime(occurred_at) <= datetime(?)');
      args.add(toIso);
    }
    if (keyword != null && keyword.trim().isNotEmpty) {
      where.add(
          '(note LIKE ? OR category_id IN (SELECT id FROM categories WHERE name LIKE ?))');
      final like = '%${keyword.trim()}%';
      args.addAll([like, like]);
    }

    final sql = StringBuffer('SELECT * FROM transactions');
    if (where.isNotEmpty) sql.write(' WHERE ${where.join(' AND ')}');
    sql.write(' ORDER BY datetime(occurred_at) DESC');

    final rows = await db.rawQuery(sql.toString(), args);
    return rows
        .map((row) => TransactionRecord.fromRow(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<TransactionRecord?> transactionById(String id) async {
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TransactionRecord.fromRow(Map<String, dynamic>.from(rows.first));
  }

  Future<List<CategoryRecord>> queryCategories({
    String? type,
    bool includeDeleted = false,
  }) async {
    final where = <String>[];
    final args = <dynamic>[];
    if (!includeDeleted) where.add('deleted_at IS NULL');
    if (type != null && type.isNotEmpty) {
      where.add('type = ?');
      args.add(type);
    }
    final sql = StringBuffer('SELECT * FROM categories');
    if (where.isNotEmpty) sql.write(' WHERE ${where.join(' AND ')}');
    // sort_order 由拖动排序写入，同一类型内通常唯一；出现重复值时用创建时间
    // 与 ID 兜底，保证界面顺序与导出顺序一致且可复现。
    sql.write(' ORDER BY sort_order ASC, datetime(created_at) ASC, id ASC');
    final rows = await db.rawQuery(sql.toString(), args);
    return rows
        .map((row) => CategoryRecord.fromRow(Map<String, dynamic>.from(row)))
        .toList();
  }

  /// 各分类的有效流水笔数，用于分类管理页展示。
  Future<Map<String, int>> categoryUsageCounts() async {
    final rows = await db.rawQuery(
      'SELECT category_id, COUNT(*) AS c FROM transactions '
      'WHERE deleted_at IS NULL GROUP BY category_id',
    );
    return {
      for (final row in rows)
        row['category_id'] as String: (row['c'] as num).toInt(),
    };
  }

  Future<void> insertTransaction(TransactionRecord transaction) async {
    await db.insert(
      'transactions',
      _transactionMap(transaction),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    changes.bump();
  }

  Future<void> updateTransaction(TransactionRecord transaction) async {
    await db.update(
      'transactions',
      _transactionMap(transaction),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
    changes.bump();
  }

  Future<void> softDeleteTransaction(String id) async {
    final now = nowIso();
    await db.update(
      'transactions',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
    changes.bump();
  }

  Future<void> saveCategory(CategoryRecord category) async {
    await db.insert(
      'categories',
      _categoryMap(category),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    changes.bump();
  }

  /// 分类下仍有未删除的流水时拒绝删除，返回 `false`。
  /// 历史流水只存 `category_id`，删掉分类会让这些流水失去归属，
  /// 因此在同一事务里先查引用数再决定是否软删除。
  Future<bool> softDeleteCategory(String id) async {
    final now = nowIso();
    var removed = false;
    await db.transaction((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM transactions '
        'WHERE category_id = ? AND deleted_at IS NULL',
        [id],
      );
      final used = (rows.first['c'] as num).toInt();
      if (used > 0) return;
      await txn.update(
        'categories',
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );
      removed = true;
    });
    if (removed) changes.bump();
    return removed;
  }

  Future<void> updateSortOrders(Map<String, int> orders) async {
    await db.transaction((txn) async {
      for (final entry in orders.entries) {
        await txn.update(
          'categories',
          {'sort_order': entry.value, 'updated_at': nowIso()},
          where: 'id = ?',
          whereArgs: [entry.key],
        );
      }
    });
    changes.bump();
  }

  Future<String?> getMeta(String key) async {
    final rows = await db.query('app_meta',
        where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    await db.insert(
      'app_meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // -------------------------------------------------------------------------
  // 月度预算
  // -------------------------------------------------------------------------

  Future<MonthBudget?> getMonthBudget(String monthKey) async {
    final rows = await db.query(
      'monthly_budgets',
      where: 'month_key = ?',
      whereArgs: [monthKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MonthBudget.fromRow(Map<String, dynamic>.from(rows.first));
  }

  Future<List<MonthBudget>> allMonthBudgets() async {
    final rows =
        await db.query('monthly_budgets', orderBy: 'month_key ASC');
    return rows
        .map((row) => MonthBudget.fromRow(Map<String, dynamic>.from(row)))
        .toList();
  }

  /// 只取窗口内的行。`month_key` 是主键，范围查询走索引，
  /// 不把全部历史月份读进内存。
  Future<List<MonthBudget>> monthBudgetsBetween(
      String fromKey, String toKey) async {
    final rows = await db.query(
      'monthly_budgets',
      where: 'month_key >= ? AND month_key <= ?',
      whereArgs: [fromKey, toKey],
      orderBy: 'month_key ASC',
    );
    return rows
        .map((row) => MonthBudget.fromRow(Map<String, dynamic>.from(row)))
        .toList();
  }

  /// 写入某月预算。覆盖 `cleared` 标记即「恢复预算」。
  Future<void> setMonthBudget(
    String monthKey,
    int amountCents, {
    String source = budgetSourceManual,
  }) async {
    final now = nowIso();
    await db.insert(
      'monthly_budgets',
      {
        'month_key': monthKey,
        'amount_cents': amountCents,
        'source': source,
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    changes.bump();
  }

  /// 清除某月预算：写一条 `cleared`、金额 0 的记录，而非删行。
  ///
  /// 有了这条记录，物化条件「当月无记录」不成立，下次打开不会被默认值
  /// 重新生成，用户才能真正退出预算。
  Future<void> clearMonthBudget(String monthKey) async {
    final now = nowIso();
    await db.insert(
      'monthly_budgets',
      {
        'month_key': monthKey,
        'amount_cents': 0,
        'source': budgetSourceCleared,
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    changes.bump();
  }

  Future<int?> getDefaultBudgetCents() async {
    final raw = await getMeta(defaultBudgetMetaKey);
    if (raw == null) return null;
    final cents = int.tryParse(raw);
    if (cents == null || cents < budgetMinCents || cents > budgetMaxCents) {
      return null;
    }
    return cents;
  }

  /// 只写默认值，不做当月物化（供导入使用）。
  Future<void> setDefaultBudgetValue(int? cents) async {
    if (cents == null || cents <= 0) {
      await db.delete('app_meta',
          where: 'key = ?', whereArgs: [defaultBudgetMetaKey]);
      return;
    }
    await setMeta(defaultBudgetMetaKey, '$cents');
  }

  /// 保存默认预算；当月无任何记录时同事务生成当月快照。
  ///
  /// 返回是否生成了当月快照，调用方据此选择提示文案。
  Future<bool> saveDefaultBudget(int? cents) async {
    final monthKey = formatMonthKey(DateTime.now());
    var generated = false;
    await db.transaction((txn) async {
      if (cents == null || cents <= 0) {
        await txn.delete('app_meta',
            where: 'key = ?', whereArgs: [defaultBudgetMetaKey]);
        return;
      }
      await txn.insert(
        'app_meta',
        {'key': defaultBudgetMetaKey, 'value': '$cents'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final existing = await txn.query(
        'monthly_budgets',
        where: 'month_key = ?',
        whereArgs: [monthKey],
        limit: 1,
      );
      if (existing.isNotEmpty) return;

      final now = nowIso();
      await txn.insert(
        'monthly_budgets',
        {
          'month_key': monthKey,
          'amount_cents': cents,
          'source': budgetSourceDefault,
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      generated = true;
    });
    changes.bump();
    return generated;
  }

  /// 清除默认预算：只删默认值，任何月记录都不动。
  Future<void> clearDefaultBudget() async {
    await db.delete('app_meta',
        where: 'key = ?', whereArgs: [defaultBudgetMetaKey]);
    changes.bump();
  }

  /// 冷启动 / 回前台时按默认值物化当月快照。
  ///
  /// 只在「当月无任何记录」时插入，已存在（含 `cleared`）一律不覆盖，
  /// 因此重复调用幂等。返回是否真的插入了。
  Future<bool> ensureMonthBudget(String monthKey) async {
    if (!budgetMonthKeyPattern.hasMatch(monthKey)) return false;
    final existing = await getMonthBudget(monthKey);
    if (existing != null) return false;

    final defaultCents = await getDefaultBudgetCents();
    if (defaultCents == null || defaultCents <= 0) return false;

    final now = nowIso();
    final inserted = await db.insert(
      'monthly_budgets',
      {
        'month_key': monthKey,
        'amount_cents': defaultCents,
        'source': budgetSourceDefault,
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (inserted != 0) changes.bump();
    return inserted != 0;
  }

  /// 导入备份时按月份合并预算：先写 `budgets`，再用 `clearedMonths` 覆盖。
  /// 不调用 [ensureMonthBudget]，避免导入过程产生额外记录。
  Future<void> applyBudgetsFromBackup({
    int? defaultCents,
    required Map<String, int> budgets,
    required List<String> clearedMonths,
  }) async {
    await db.transaction((txn) async {
      if (defaultCents == null || defaultCents <= 0) {
        await txn.delete('app_meta',
            where: 'key = ?', whereArgs: [defaultBudgetMetaKey]);
      } else {
        await txn.insert(
          'app_meta',
          {'key': defaultBudgetMetaKey, 'value': '$defaultCents'},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      final now = nowIso();
      for (final entry in budgets.entries) {
        if (!budgetMonthKeyPattern.hasMatch(entry.key)) continue;
        final cents = entry.value;
        if (cents < budgetMinCents || cents > budgetMaxCents) continue;
        await txn.insert(
          'monthly_budgets',
          {
            'month_key': entry.key,
            'amount_cents': cents,
            'source': budgetSourceManual,
            'created_at': now,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // cleared 后写，同月以清除为准
      for (final key in clearedMonths) {
        if (!budgetMonthKeyPattern.hasMatch(key)) continue;
        await txn.insert(
          'monthly_budgets',
          {
            'month_key': key,
            'amount_cents': 0,
            'source': budgetSourceCleared,
            'created_at': now,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    changes.bump();
  }

  Future<List<TransactionRecord>> allTransactionsForBackup() =>
      queryTransactions(includeDeleted: true);

  Future<List<CategoryRecord>> allCategoriesForBackup() =>
      queryCategories(includeDeleted: true);

  Future<void> replaceAllFromBackup({
    required List<TransactionRecord> transactions,
    required List<CategoryRecord> categories,
  }) async {
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('categories');
      for (final category in categories) {
        await txn.insert('categories', _categoryMap(category));
      }
      for (final transaction in transactions) {
        await txn.insert('transactions', _transactionMap(transaction));
      }
    });
    await _seedPresets();
    changes.bump();
  }

  Future<void> clearAll() async {
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('categories');
      await txn.delete('monthly_budgets');
      await txn.delete('app_meta',
          where: 'key = ?', whereArgs: [defaultBudgetMetaKey]);
    });
    await _seedPresets();
    changes.bump();
  }
}
