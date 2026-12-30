import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 月历中的变化只作用于草稿，选择确定后才更新活动日期。
class DatePickerExample extends StatefulWidget {
  const DatePickerExample({super.key});
  @override
  State<DatePickerExample> createState() => _DatePickerExampleState();
}

class _DatePickerExampleState extends State<DatePickerExample> {
  DateTime _day = DateTime(2026, 12, 26);
  @override
  Widget build(BuildContext context) => MyCard(
    title: '活动日期',
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      spacing: 12,
      children: [
        AndroidDatePicker(
          value: _day,
          min: DateTime(2026, 12, 24),
          max: DateTime(2027, 1, 10),
          semanticLabel: '活动日期',
          onChanged: (day) {
            if (day != null) setState(() => _day = day);
          },
        ),
        // 起止日期分别换行，避免窄屏或放大文字时只剩单个“日”字。
        Wrap(
          spacing: 20,
          runSpacing: 6,
          children: [
            Div(child: '开始：2026-12-24'),
            Div(child: '截止：2027-01-10'),
          ],
        ),
      ],
    ),
  );
}
