import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Pick a date and time.
class M2ScheduleExample extends StatefulWidget {
  const M2ScheduleExample({super.key});

  @override
  State<M2ScheduleExample> createState() => _M2ScheduleExampleState();
}

class _M2ScheduleExampleState extends State<M2ScheduleExample> {
  DateTime day = DateTime.now();
  Duration time = const .new(hours: 9);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      const Text('Visit time'),
      M2DatePicker(
        value: day,
        onChanged: (v) {
          if (v != null) setState(() => day = v);
        },
      ),
      M2TimePicker(
        value: time,
        min: const .new(hours: 9),
        max: const .new(hours: 18),
        minuteStep: 15,
        onChanged: (v) {
          if (v != null) setState(() => time = v);
        },
      ),
      Text(
        "${day.month}/${day.day} ${time.inHours}:${(time.inMinutes % 60).toString().padLeft(2, '0')}",
      ),
    ],
  );
}
