import 'package:core_widgets/base_widgets.dart' show DatePicker, TimePicker;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Limit dates and round time slots.
@Preview(
  name: 'Limit dates and round time slots',
  group: 'Base widgets',
  size: .new(640, 510),
)
Widget baseSchedule() => const CoreExample(child: BaseScheduleExample());

/// Limit dates and round time slots.
class const BaseScheduleExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final day = useState(DateTime(2027, 4, 8));
    final time = useState<Duration>(const .new(hours: 9));

    return SizedBox(
      width: 248,
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          // #region usage
          DatePicker(
            value: day.value,
            min: .new(2027, 4, 1),
            max: .new(2027, 4, 30),
            confirmText: 'Apply',
            style: const .new(
              padding: .all(12),
              bgColor: .new(0xffe9efff),
              color: .new(0xff244787),
            ),
            onChanged: (v) {
              if (v != null) day.value = v;
            },
          ),
          // #endregion usage
          // #region time
          TimePicker(
            value: time.value,
            min: const .new(hours: 9),
            max: const .new(hours: 17),
            minuteStep: 15,
            style: const .new(
              padding: .all(12),
              bgColor: .new(0xffe9efff),
              color: .new(0xff244787),
            ),
            onChanged: (v) {
              if (v != null) time.value = v;
            },
          ),
          // #endregion time
          Div(
            child:
                "Apr ${day.value.day} at ${time.value.inHours}:${(time.value.inMinutes % 60).toString().padLeft(2, '0')}",
          ),
        ],
      ),
    );
  }
}
