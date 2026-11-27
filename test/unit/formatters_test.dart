import 'package:flutter_test/flutter_test.dart';
import 'package:tilanqiao/core/formatters.dart';

void main() {
  group('金额解析', () {
    test('整数元转为分', () {
      expect(parseAmountToCents('35'), 3500);
    });

    test('一位小数补零', () {
      expect(parseAmountToCents('35.5'), 3550);
    });

    test('两位小数', () {
      expect(parseAmountToCents('128.50'), 12850);
    });

    test('千分位分隔符', () {
      expect(parseAmountToCents('1,280.00'), 128000);
    });

    test('非法输入返回 null', () {
      expect(parseAmountToCents('12.345'), isNull);
      expect(parseAmountToCents('abc'), isNull);
      expect(parseAmountToCents(''), isNull);
    });

    test('金额展示格式化', () {
      expect(formatCents(12850), '128.50');
    });
  });

  group('金额展示', () {
    test('带符号金额使用 U+2212 减号', () {
      expect(formatSignedCents(3500, isExpense: true), '−35.00');
      expect(formatSignedCents(3500, isExpense: false), '+35.00');
    });

    test('输入态千分位保留小数位', () {
      expect(formatAmountInput('1234'), '1,234');
      expect(formatAmountInput('1234.5'), '1,234.5');
      expect(formatAmountInput(''), '');
      expect(formatAmountInput('0'), '0');
    });

    test('紧凑金额不带小数', () {
      expect(formatCompactCents(421350), '4,214');
    });
  });

  group('时间格式', () {
    test('ISO 字符串带时区偏移', () {
      final iso = toIsoWithOffset(DateTime(2026, 11, 27, 12, 30));
      expect(iso, contains('2026-11-27T12:30:00'));
      expect(RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(iso), isTrue);
    });

    test('解析后保持同一时刻', () {
      final source = DateTime(2026, 11, 27, 12, 30);
      final parsed = parseIso(toIsoWithOffset(source)).toLocal();
      expect(parsed, source);
    });

    test('月份键与标签', () {
      expect(formatMonthKey(DateTime(2026, 11, 5)), '2026-11');
      expect(formatMonthKeyLabel('2026-11'), '2026年11月');
      expect(monthKeyFromIso('2026-11-05T10:00:00.000+08:00'), '2026-11');
    });

    test('秒级时间戳格式', () {
      expect(
        formatIsoSecond('2026-11-27T12:31:02.000+08:00'),
        '2026-11-27 12:31:02',
      );
    });
  });
}
