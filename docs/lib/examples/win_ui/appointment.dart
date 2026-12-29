import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Combine a calendar with time fields.
class WinAppointmentExample extends StatefulWidget {
  const WinAppointmentExample({super.key});

  @override
  State<WinAppointmentExample> createState() => _WinAppointmentExampleState();
}

class _WinAppointmentExampleState extends State<WinAppointmentExample> {
  DateTime day = DateTime.now();
  Duration time = const .new(hours: 10);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      WinCalendar(
        value: day,
        rowHeight: 30,
        onChanged: (v) => setState(() => day = v),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          WinDatePicker(
            value: day,
            confirmText: 'OK',
            cancelText: 'Cancel',
            placeholder: 'Date',
            semanticLabel: 'Choose a date',
            onChanged: (v) {
              if (v != null) setState(() => day = v);
            },
          ),
          WinTimePicker(
            value: time,
            confirmText: 'OK',
            cancelText: 'Cancel',
            placeholder: 'Time',
            semanticLabel: 'Choose a time',
            minuteStep: 15,
            onChanged: (v) {
              if (v != null) setState(() => time = v);
            },
          ),
        ],
      ),
    ],
  );
}
