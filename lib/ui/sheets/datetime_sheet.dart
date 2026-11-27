import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// P18 日期时间选择器：底部弹层，日期与时间双滚轮。
///
/// 不允许选未来时间——记账记的是已经发生的事。
/// 上限按所选日期走：选今天才卡到此刻，选更早的日期则时间不限。
Future<DateTime?> showDateTimeSheet(
  BuildContext context, {
  required DateTime initial,
  String title = '选择日期时间',
  bool dateOnly = false,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _DateTimeSheet(
      initial: initial,
      title: title,
      dateOnly: dateOnly,
    ),
  );
}

class _DateTimeSheet extends StatefulWidget {
  final DateTime initial;
  final String title;
  final bool dateOnly;

  const _DateTimeSheet({
    required this.initial,
    required this.title,
    required this.dateOnly,
  });

  @override
  State<_DateTimeSheet> createState() => _DateTimeSheetState();
}

class _DateTimeSheetState extends State<_DateTimeSheet> {
  /// CupertinoDatePicker 断言 initialDateTime 不得晚于 maximumDate，
  /// 导入的备份里可能带未来时间的记录，进弹层前先夹到此刻。
  ///
  /// 注意必须在 initState 里算好：写成 `late ... = _clamp(...)` 的话是惰性求值，
  /// 会在 build 里首次访问时才执行，那时拿到的 now 比 build 里的 maximumDate 还晚，
  /// 断言直接炸。
  late DateTime _value;

  @override
  void initState() {
    super.initState();
    _value = _clamp(widget.initial);
  }

  static DateTime _clamp(DateTime value) {
    final now = DateTime.now();
    return value.isAfter(now) ? now : value;
  }

  bool get _isToday {
    final now = DateTime.now();
    return _value.year == now.year &&
        _value.month == now.month &&
        _value.day == now.day;
  }

  /// 时间滚轮的上限依赖所选日期，日期一变就得让它重建，否则上限不会跟着变。
  String get _dateKey => 'time-${_value.year}-${_value.month}-${_value.day}';

  void _onDateChanged(DateTime picked) {
    final now = DateTime.now();
    var next = DateTime(
      picked.year,
      picked.month,
      picked.day,
      _value.hour,
      _value.minute,
    );
    // 从过去的日期切回今天时，原来的时分可能已经超过此刻
    if (next.isAfter(now)) next = now;
    setState(() => _value = next);
  }

  void _onTimeChanged(DateTime picked) {
    setState(() {
      _value = DateTime(
        _value.year,
        _value.month,
        _value.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final now = DateTime.now();

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            SheetHeader(title: widget.title),
            SizedBox(
              height: 180,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness:
                      palette.isDark ? Brightness.dark : Brightness.light,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle:
                        TextStyle(fontSize: 16, color: palette.ink),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: CupertinoDatePicker(
                        mode: CupertinoDatePickerMode.date,
                        initialDateTime: _value,
                        minimumDate: DateTime(2000),
                        maximumDate: now,
                        onDateTimeChanged: _onDateChanged,
                      ),
                    ),
                    if (!widget.dateOnly)
                      Expanded(
                        flex: 2,
                        child: CupertinoDatePicker(
                          key: ValueKey(_dateKey),
                          mode: CupertinoDatePickerMode.time,
                          initialDateTime: _value,
                          // 选今天才限制到此刻；选更早的日期时全天都合法
                          maximumDate: _isToday ? now : null,
                          use24hFormat: true,
                          onDateTimeChanged: _onTimeChanged,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_clamp(_value)),
                    child: const Text('确定'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
