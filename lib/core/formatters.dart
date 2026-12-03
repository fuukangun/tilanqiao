import 'package:intl/intl.dart';

final NumberFormat _moneyFormatter = NumberFormat('#,##0.00', 'zh_CN');
final DateFormat _dateTimeFormatter = DateFormat('yyyy年MM月dd日 HH:mm');
final DateFormat _shortDateFormatter = DateFormat('MM月dd日 HH:mm');
final DateFormat _monthDayFormatter = DateFormat('MM月dd日');
final DateFormat _timeFormatter = DateFormat('HH:mm');

/// 整数分转展示金额，如 2350 -> 23.50
String formatCents(int cents) => _moneyFormatter.format(cents / 100);

/// 带正负号的金额，如 -2350 -> −23.50（使用 U+2212 减号，视觉更居中）
String formatSignedCents(int cents, {required bool isExpense}) {
  final sign = isExpense ? '−' : '+';
  return '$sign${formatCents(cents)}';
}

/// 输入字符串解析为整数分。仅接受数字与一个小数点，最多两位小数。
int? parseAmountToCents(String input) {
  final text = input.trim().replaceAll(',', '');
  if (text.isEmpty) return null;
  final regex = RegExp(r'^\d+(\.\d{0,2})?$');
  if (!regex.hasMatch(text)) return null;
  final parts = text.split('.');
  final yuan = int.tryParse(parts[0]);
  if (yuan == null) return null;
  final fraction = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
  return yuan * 100 + int.parse(fraction);
}

/// 输入草稿实时格式化：整数部分加千分位，保留已输入的小数位。
/// 空字符串返回空；"0" 保持 "0"；"1234.5" -> "1,234.5"
String formatAmountInput(String raw) {
  if (raw.isEmpty) return '';
  final parts = raw.split('.');
  final integerPart = parts.first;
  if (integerPart.isEmpty) return raw;
  final digits = integerPart.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return raw;
  final grouped = NumberFormat('#,##0', 'zh_CN').format(int.parse(digits));
  return parts.length > 1 ? '$grouped.${parts[1]}' : grouped;
}

/// 生成带时区偏移的 ISO 8601 字符串，如 2026-11-27T12:30:00.000+08:00
String toIsoWithOffset(DateTime dateTime) {
  final local = dateTime.isUtc ? dateTime.toLocal() : dateTime;
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final hours = offset.inHours.abs().toString().padLeft(2, '0');
  final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
  return '${local.toIso8601String()}$sign$hours:$minutes';
}

String nowIso() => toIsoWithOffset(DateTime.now());

DateTime parseIso(String value) => DateTime.parse(value);

String formatDate(String iso) {
  final dt = parseIso(iso).toLocal();
  return _dateTimeFormatter.format(dt);
}

/// 列表用的相对时间：今天 12:30 / 昨天 18:00 / 11月04日 08:12
String formatRelativeDateTime(String iso) {
  final dt = parseIso(iso).toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(dt.year, dt.month, dt.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return '今天 ${_timeFormatter.format(dt)}';
  if (diff == 1) return '昨天 ${_timeFormatter.format(dt)}';
  if (dt.year == now.year) return _shortDateFormatter.format(dt);
  return '${dt.year}年${_monthDayFormatter.format(dt)}';
}

/// 分组头用的月份标签：2026年11月
String formatMonthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

String formatMonthLabel(int year, int month) => '$year年$month月';

/// 把 2026-11 转成 2026年11月
String formatMonthKeyLabel(String key) {
  final parts = key.split('-');
  if (parts.length != 2) return key;
  final month = int.tryParse(parts[1]);
  if (month == null) return key;
  return '${parts[0]}年$month月';
}

String monthKeyFromIso(String iso) {
  final dt = parseIso(iso).toLocal();
  return formatMonthKey(dt);
}

/// 报表 X 轴月份标签。
///
/// [dense] = true 用于 12 个标签并排的柱图（不加「月」，否则 `10月` 会挤）；
/// false 用于只标 5 个位置的折线。
/// 跨年时只有「首月」与「1 月」带年份（`26/1`），其余只写月份：
/// 既消歧又不啰嗦。
String formatAxisMonthLabel(
  String monthKey, {
  required bool isFirst,
  required bool dense,
}) {
  final month = int.parse(monthKey.substring(5, 7));
  if (isFirst || month == 1) {
    return '${monthKey.substring(2, 4)}/$month';
  }
  return dense ? '$month' : '$month月';
}

/// 报表折线的紧凑金额：12,800 / 4,214（不带小数）
String formatCompactCents(int cents) =>
    NumberFormat('#,##0', 'zh_CN').format((cents / 100).round());

/// 表单里的日期行：今天 12:30 / 昨天 18:00 / 11月04日 08:12 / 2025年11月04日 08:12
String formatFieldDateTime(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final time =
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  if (today == target) return '今天 $time';
  if (today.difference(target).inDays == 1) return '昨天 $time';
  if (date.year == now.year) return '${date.month}月${date.day}日 $time';
  return '${date.year}年${date.month}月${date.day}日 $time';
}

/// 详情页的时间戳：2026-11-27 12:31:02
String formatIsoSecond(String iso) {
  final dt = parseIso(iso).toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
}
