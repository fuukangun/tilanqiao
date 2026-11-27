import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// P18 日期时间选择器：底部弹层，日期与时间双滚轮 + 「今天」快捷。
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
  late DateTime _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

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
            SheetHeader(
              title: widget.title,
              trailing: TextButton(
                onPressed: () => setState(() => _value = DateTime.now()),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('今天'),
              ),
            ),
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
                        maximumDate: DateTime(2100, 12, 31),
                        onDateTimeChanged: (picked) {
                          setState(() {
                            _value = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              _value.hour,
                              _value.minute,
                            );
                          });
                        },
                      ),
                    ),
                    if (!widget.dateOnly)
                      Expanded(
                        flex: 2,
                        child: CupertinoDatePicker(
                          mode: CupertinoDatePickerMode.time,
                          initialDateTime: _value,
                          use24hFormat: true,
                          onDateTimeChanged: (picked) {
                            setState(() {
                              _value = DateTime(
                                _value.year,
                                _value.month,
                                _value.day,
                                picked.hour,
                                picked.minute,
                              );
                            });
                          },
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
                    onPressed: () => Navigator.of(context).pop(_value),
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
