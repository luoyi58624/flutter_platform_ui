import 'package:core_widgets/base_widgets.dart' show DatePicker, TimePicker;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Limit dates and round time slots.
class const BaseScheduleExample({super.key}) extends StatefulWidget {
  @override
  State<BaseScheduleExample> createState() => _BaseScheduleExampleState();
}

class _BaseScheduleExampleState extends State<BaseScheduleExample> {
  DateTime day = DateTime(2027, 4, 8);
  Duration time = const .new(hours: 9);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 248,
    child: Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        DatePicker(
          value: day,
          min: .new(2027, 4, 1),
          max: .new(2027, 4, 30),
          confirmText: 'Apply',
          style: const .new(
            padding: .all(12),
            bgColor: .new(0xffe9efff),
            color: .new(0xff244787),
          ),
          onChanged: (v) {
            if (v != null) setState(() => day = v);
          },
        ),
        TimePicker(
          value: time,
          min: const .new(hours: 9),
          max: const .new(hours: 17),
          minuteStep: 15,
          style: const .new(
            padding: .all(12),
            bgColor: .new(0xffe9efff),
            color: .new(0xff244787),
          ),
          onChanged: (v) {
            if (v != null) setState(() => time = v);
          },
        ),
        Div(
          child:
              "Apr ${day.day} at ${time.inHours}:${(time.inMinutes % 60).toString().padLeft(2, '0')}",
        ),
      ],
    ),
  );
}
