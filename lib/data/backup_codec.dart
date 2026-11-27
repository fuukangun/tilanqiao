import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

import '../core/constants.dart';
import 'models.dart';

Object? _canonical(Object? value) {
  if (value is Map<String, dynamic>) {
    final keys = value.keys.toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is Map) {
    final keys = value.keys.map((e) => e.toString()).toList()..sort();
    return {
      for (final key in keys) key: _canonical(value[key]),
    };
  }
  if (value is List) {
    return value.map(_canonical).toList();
  }
  return value;
}

String computeChecksum(BackupData data) {
  final canonical = _canonical(data.toJson());
  final bytes = utf8.encode(jsonEncode(canonical));
  return 'sha256:${sha256.convert(bytes).toString()}';
}

String encodeBackup(BackupFile backup) => jsonEncode(backup.toJson());

BackupFile? tryDecodeBackup(String content) {
  try {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) return null;
    return BackupFile.fromJson(decoded);
  } catch (_) {
    return null;
  }
}

bool verifyChecksum(BackupFile backup) =>
    computeChecksum(backup.data) == backup.checksum;

String buildBackupFileName(DateTime now) {
  final stamp = DateFormat('yyyyMMdd-HHmmss').format(now);
  return 'tilanqiao-backup-$stamp.json';
}

BackupFile buildBackupFile({
  required BackupData data,
  required String appVersion,
  DateTime? now,
}) {
  final time = now ?? DateTime.now();
  return BackupFile(
    format: backupFormat,
    schemaVersion: backupSchemaVersion,
    appVersion: appVersion,
    exportedAt: time.toIso8601String(),
    currency: currencyCode,
    device: const {'platform': 'android'},
    data: data,
    checksum: computeChecksum(data),
  );
}
