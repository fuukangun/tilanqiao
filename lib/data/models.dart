class TransactionRecord {
  final String id;
  final String type;
  final int amountCents;
  final String categoryId;
  final String? note;
  final String occurredAt;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  const TransactionRecord({
    required this.id,
    required this.type,
    required this.amountCents,
    required this.categoryId,
    this.note,
    required this.occurredAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
  bool get isExpense => type == 'expense';

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'amountCents': amountCents,
        'categoryId': categoryId,
        'note': note,
        'occurredAt': occurredAt,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'deletedAt': deletedAt,
      };

  factory TransactionRecord.fromJson(Map<String, dynamic> json) {
    return TransactionRecord(
      id: json['id'] as String,
      type: json['type'] as String,
      amountCents: (json['amountCents'] as num).toInt(),
      categoryId: json['categoryId'] as String,
      note: json['note'] as String?,
      occurredAt: json['occurredAt'] as String,
      createdAt: json['createdAt'] as String,
      updatedAt: json['updatedAt'] as String,
      deletedAt: json['deletedAt'] as String?,
    );
  }

  /// 从 SQLite 行构造。数据库列名为 snake_case，与备份 JSON 的 camelCase 不同，
  /// 这里同时兼容两种键名，避免查询结果解析失败。
  factory TransactionRecord.fromRow(Map<String, dynamic> row) {
    final amount = row['amount_cents'] ?? row['amountCents'];
    final category = row['category_id'] ?? row['categoryId'];
    final occurred = row['occurred_at'] ?? row['occurredAt'];
    final created = row['created_at'] ?? row['createdAt'];
    final updated = row['updated_at'] ?? row['updatedAt'];
    final deleted = row['deleted_at'] ?? row['deletedAt'];

    return TransactionRecord(
      id: row['id'] as String,
      type: row['type'] as String,
      amountCents: (amount as num).toInt(),
      categoryId: category as String,
      note: row['note'] as String?,
      occurredAt: occurred as String,
      createdAt: created as String,
      updatedAt: updated as String,
      deletedAt: deleted as String?,
    );
  }

  TransactionRecord copyWith({
    String? id,
    String? type,
    int? amountCents,
    String? categoryId,
    String? note,
    String? occurredAt,
    String? createdAt,
    String? updatedAt,
    Object? deletedAt = _sentinel,
  }) {
    return TransactionRecord(
      id: id ?? this.id,
      type: type ?? this.type,
      amountCents: amountCents ?? this.amountCents,
      categoryId: categoryId ?? this.categoryId,
      note: note ?? this.note,
      occurredAt: occurredAt ?? this.occurredAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, _sentinel)
          ? this.deletedAt
          : deletedAt as String?,
    );
  }

  static const Object _sentinel = Object();
}

class CategoryRecord {
  final String id;
  final String name;
  final String type;
  final String icon;
  final String color;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  const CategoryRecord({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'icon': icon,
        'color': color,
        'sortOrder': sortOrder,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'deletedAt': deletedAt,
      };

  factory CategoryRecord.fromJson(Map<String, dynamic> json) {
    return CategoryRecord(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      icon: json['icon'] as String? ?? 'dots',
      color: json['color'] as String? ?? '#888780',
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 99,
      createdAt:
          json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      updatedAt:
          json['updatedAt'] as String? ?? DateTime.now().toIso8601String(),
      deletedAt: json['deletedAt'] as String?,
    );
  }

  /// 从 SQLite 行构造，兼容 snake_case 列名。
  factory CategoryRecord.fromRow(Map<String, dynamic> row) {
    final sortOrder = row['sort_order'] ?? row['sortOrder'];
    final created = row['created_at'] ?? row['createdAt'];
    final updated = row['updated_at'] ?? row['updatedAt'];
    final deleted = row['deleted_at'] ?? row['deletedAt'];
    final now = DateTime.now().toIso8601String();

    return CategoryRecord(
      id: row['id'] as String,
      name: row['name'] as String,
      type: row['type'] as String,
      icon: row['icon'] as String? ?? 'dots',
      color: row['color'] as String? ?? '#888780',
      sortOrder: (sortOrder as num?)?.toInt() ?? 99,
      createdAt: created as String? ?? now,
      updatedAt: updated as String? ?? now,
      deletedAt: deleted as String?,
    );
  }

  CategoryRecord copyWith({
    String? name,
    String? icon,
    String? color,
    int? sortOrder,
    String? updatedAt,
    Object? deletedAt = _sentinel,
  }) {
    return CategoryRecord(
      id: id,
      name: name ?? this.name,
      type: type,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, _sentinel)
          ? this.deletedAt
          : deletedAt as String?,
    );
  }

  static const Object _sentinel = Object();
}

class BackupData {
  final List<CategoryRecord> categories;
  final List<TransactionRecord> transactions;
  final Map<String, dynamic> settings;

  const BackupData({
    required this.categories,
    required this.transactions,
    required this.settings,
  });

  Map<String, dynamic> toJson() => {
        'categories': categories.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'settings': settings,
      };

  factory BackupData.fromJson(Map<String, dynamic> json) {
    return BackupData(
      categories: (json['categories'] as List? ?? [])
          .map((e) =>
              CategoryRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      transactions: (json['transactions'] as List? ?? [])
          .map((e) =>
              TransactionRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      settings: Map<String, dynamic>.from(json['settings'] as Map? ?? {}),
    );
  }
}

class BackupFile {
  final String format;
  final int schemaVersion;
  final String appVersion;
  final String exportedAt;
  final String currency;
  final Map<String, dynamic>? device;
  final BackupData data;
  final String checksum;

  const BackupFile({
    required this.format,
    required this.schemaVersion,
    required this.appVersion,
    required this.exportedAt,
    required this.currency,
    this.device,
    required this.data,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
        'format': format,
        'schemaVersion': schemaVersion,
        'appVersion': appVersion,
        'exportedAt': exportedAt,
        'currency': currency,
        'device': device,
        'data': data.toJson(),
        'checksum': checksum,
      };

  factory BackupFile.fromJson(Map<String, dynamic> json) {
    return BackupFile(
      format: json['format'] as String? ?? '',
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 0,
      appVersion: json['appVersion'] as String? ?? '',
      exportedAt: json['exportedAt'] as String? ?? '',
      currency: json['currency'] as String? ?? '',
      device: json['device'] == null
          ? null
          : Map<String, dynamic>.from(json['device'] as Map),
      data: BackupData.fromJson(
          Map<String, dynamic>.from(json['data'] as Map? ?? {})),
      checksum: json['checksum'] as String? ?? '',
    );
  }
}
