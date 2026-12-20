import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// منتقي تاريخ ووقت عربي: أرقام 0-9، أشهر سورية، الأسبوع يبدأ من السبت، ووقت 12 ساعة (ص/م).
Future<DateTime?> showAppDateTimePicker(
  BuildContext context, {
  required DateTime initial,
  bool withTime = true,
  String title = 'اختر التاريخ والوقت',
  Color? accent,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (BuildContext ctx) {
      return _DateTimeDialog(
        initial: initial,
        withTime: withTime,
        title: title,
        accent: accent ?? AppColors.navy,
      );
    },
  );
}

class _DateTimeDialog extends StatefulWidget {
  const _DateTimeDialog({
    required this.initial,
    required this.withTime,
    required this.title,
    required this.accent,
  });

  final DateTime initial;
  final bool withTime;
  final String title;
  final Color accent;

  @override
  State<_DateTimeDialog> createState() => _DateTimeDialogState();
}

class _DateTimeDialogState extends State<_DateTimeDialog> {
  late int _year;
  late int _month;
  late int _day;
  late int _hour12;
  late int _minute;
  late bool _pm;
  late final FixedExtentScrollController _hourCtrl;
  late final FixedExtentScrollController _minuteCtrl;
  late final FixedExtentScrollController _ampmCtrl;

  @override
  void initState() {
    super.initState();
    final DateTime d = widget.initial;
    _year = d.year;
    _month = d.month;
    _day = d.day;
    _hour12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    _minute = d.minute;
    _pm = d.hour >= 12;
    _hourCtrl = FixedExtentScrollController(initialItem: _hour12 - 1);
    _minuteCtrl = FixedExtentScrollController(initialItem: _minute);
    _ampmCtrl = FixedExtentScrollController(initialItem: _pm ? 1 : 0);
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minuteCtrl.dispose();
    _ampmCtrl.dispose();
    super.dispose();
  }

  int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  void _shiftMonth(int delta) {
    setState(() {
      int m = _month + delta;
      int y = _year;
      while (m < 1) {
        m += 12;
        y--;
      }
      while (m > 12) {
        m -= 12;
        y++;
      }
      _month = m;
      _year = y;
      final int maxDay = _daysInMonth(_year, _month);
      if (_day > maxDay) _day = maxDay;
    });
  }

  void _setNow() {
    final DateTime n = DateTime.now();
    setState(() {
      _year = n.year;
      _month = n.month;
      _day = n.day;
      _hour12 = n.hour % 12 == 0 ? 12 : n.hour % 12;
      _minute = n.minute;
      _pm = n.hour >= 12;
    });
    _hourCtrl.jumpToItem(_hour12 - 1);
    _minuteCtrl.jumpToItem(_minute);
    _ampmCtrl.jumpToItem(_pm ? 1 : 0);
  }

  void _confirm() {
    if (!widget.withTime) {
      Navigator.of(context).pop(DateTime(_year, _month, _day));
      return;
    }
    final int hour24 = (_hour12 % 12) + (_pm ? 12 : 0);
    Navigator.of(context).pop(DateTime(_year, _month, _day, hour24, _minute));
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = widget.accent;
    final DateTime first = DateTime(_year, _month, 1);
    final int offset = (first.weekday + 1) % 7; // السبت = 0
    final int days = _daysInMonth(_year, _month);
    final DateTime today = DateTime.now();

    final List<Widget> cells = <Widget>[
      for (int i = 0; i < offset; i++) const SizedBox.shrink(),
      for (int d = 1; d <= days; d++)
        _dayCell(
          d,
          accent,
          isToday: today.year == _year && today.month == _month && today.day == d,
        ),
    ];

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => _shiftMonth(-1),
                    icon: const DirectionalIcon(Icons.chevron_right),
                  ),
                  Expanded(
                    child: Text(
                      '${kMonthNames[_month - 1]} $_year',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _shiftMonth(1),
                    icon: const DirectionalIcon(Icons.chevron_left),
                  ),
                ],
              ),
              Row(
                children: <Widget>[
                  for (final String w in kWeekdayShort)
                    Expanded(
                      child: Center(
                        child: Text(
                          w,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: cells,
              ),
              if (widget.withTime) ...<Widget>[
                const Divider(height: 16),
                SizedBox(
                  height: 132,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _wheel(
                            controller: _hourCtrl,
                            count: 12,
                            label: (int i) => '${i + 1}',
                            looping: true,
                            onChanged: (int i) => _hour12 = i + 1,
                          ),
                        ),
                        const Text(
                          ':',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                        ),
                        Expanded(
                          child: _wheel(
                            controller: _minuteCtrl,
                            count: 60,
                            label: (int i) => two(i),
                            looping: true,
                            onChanged: (int i) => _minute = i,
                          ),
                        ),
                        Expanded(
                          child: _wheel(
                            controller: _ampmCtrl,
                            count: 2,
                            label: (int i) => i == 0 ? 'ص' : 'م',
                            looping: false,
                            onChanged: (int i) => _pm = i == 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  TextButton(onPressed: _setNow, child: const Text('الآن')),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('إلغاء'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _confirm,
                    child: const Text('تأكيد'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayCell(int d, Color accent, {required bool isToday}) {
    final bool selected = d == _day;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => setState(() => _day = d),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? accent : null,
            border: (!selected && isToday) ? Border.all(color: accent) : null,
          ),
          child: Text(
            '$d',
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? Colors.white : AppColors.text,
            ),
          ),
        ),
      ),
    );
  }

  Widget _wheel({
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) label,
    required bool looping,
    required ValueChanged<int> onChanged,
  }) {
    return CupertinoPicker(
      scrollController: controller,
      itemExtent: 40,
      looping: looping,
      onSelectedItemChanged: (int i) => onChanged(((i % count) + count) % count),
      children: <Widget>[
        for (int i = 0; i < count; i++)
          Center(
            child: Text(
              label(i),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
      ],
    );
  }
}
