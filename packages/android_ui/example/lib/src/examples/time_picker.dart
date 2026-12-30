import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 会议时间使用 5 分钟步长，取消表盘不会改变已保存时间。
class TimePickerExample extends StatefulWidget {
  const TimePickerExample({super.key});
  @override
  State<TimePickerExample> createState() => _TimePickerExampleState();
}

class _TimePickerExampleState extends State<TimePickerExample> {
  Duration _time = Duration(hours: 9, minutes: 30);
  @override
  Widget build(BuildContext context) => MyCard(
    title: '会议时间',
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      spacing: 12,
      children: [
        AndroidTimePicker(
          value: _time,
          min: Duration(hours: 8),
          max: Duration(hours: 18),
          minuteStep: 5,
          semanticLabel: '会议时间',
          onChanged: (time) {
            if (time != null) setState(() => _time = time);
          },
        ),
        Div(child: '可选时间：08:00 至 18:00，每 5 分钟一档'),
      ],
    ),
  );
}
