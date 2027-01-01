import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 从月历中取连续日期。起止值按时间展示，反向选择时保留另一端作为键盘锚点。
class const IntervalSample({super.key}) extends StatefulWidget {
  @override
  State<IntervalSample> createState() => _Interval();
}

class _Interval extends State<IntervalSample> {
  final _today = DateTime(2026, 12, 15);
  late WinDateRange _range = .new(_today, .new(2026, 12, 19));
  String _day(DateTime d) => '${d.year} 年 ${d.month} 月 ${d.day} 日';
  void _preset(int days) => setState(() {
    _range = .new(_today, .new(_today.year, _today.month, _today.day + days - 1));
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoPair(
        Div(
          style: .new(
            vars: {Tokens.picker: WinPickerThemeData(today: _today, itemStyle: .new(height: 34))},
          ),
          child: WinRangeCalendar(selection: _range, maxDays: 31, onRangeChanged: (v) => setState(() => _range = v)),
        ),
        Column(
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            DemoGroup('日期范围', [
              WinPropertyRow('开始', _day(_range.start), labelWidth: 48),
              WinPropertyRow('结束', _day(_range.end), labelWidth: 48),
              WinPropertyRow('天数', '${_range.days} 天（含首尾）', labelWidth: 48),
            ]),
            DemoCommands([
              for (final n in [1, 7, 14, 31])
                Button(key: ValueKey('period-$n'), onTap: (_) => _preset(n), child: n == 1 ? '今天' : '未来 $n 天'),
            ]),
          ],
        ),
        minColumn: 248,
      ),
      const Text('拖动选择连续日期，按住 Shift 点击或按方向键调整范围，最多 31 天。'),
    ],
  );
}
