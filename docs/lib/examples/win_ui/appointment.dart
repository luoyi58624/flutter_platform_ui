import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Calendar and time.
@Preview(name: 'Calendar and time', group: 'Windows', size: .new(640, 554))
Widget winAppointment() =>
    const WinStartExample(child: WinAppointmentExample());

/// Combine a calendar with time fields.
class WinAppointmentExample extends HookWidget {
  const WinAppointmentExample({super.key});

  @override
  Widget build(BuildContext context) {
    final day = useState(DateTime.now());
    final time = useState<Duration>(const .new(hours: 10));

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region usage
        Div(
          style: .new(
            vars: {
              Tokens.picker: WinPickerThemeData(itemStyle: .new(height: 30)),
            },
          ),
          child: WinCalendar(value: day.value, onChanged: (v) => day.value = v),
        ),
        // #endregion usage
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // #region date
            DatePicker(
              value: day.value,
              confirmText: 'OK',
              cancelText: 'Cancel',
              placeholder: 'Date',
              semanticLabel: 'Choose a date',
              onChanged: (v) {
                if (v != null) day.value = v;
              },
            ),
            // #endregion date
            // #region time
            TimePicker(
              value: time.value,
              confirmText: 'OK',
              cancelText: 'Cancel',
              placeholder: 'Time',
              semanticLabel: 'Choose a time',
              minuteStep: 15,
              onChanged: (v) {
                if (v != null) time.value = v;
              },
            ),
            // #endregion time
          ],
        ),
      ],
    );
  }
}
