import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Schedule a visit.
@Preview(name: 'Schedule a visit', group: 'Material 2', size: .new(640, 570))
Widget m2Schedule() =>
    const AndroidStartExample(child: AndroidScheduleExample());

/// Pick a date and time.
class AndroidScheduleExample extends HookWidget {
  const AndroidScheduleExample({super.key});

  @override
  Widget build(BuildContext context) {
    final day = useState(DateTime.now());
    final time = useState<Duration>(const .new(hours: 9));

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        const Text('Visit time'),
        // #region usage
        AndroidDatePicker(
          value: day.value,
          onChanged: (v) {
            if (v != null) day.value = v;
          },
        ),
        // #endregion usage
        // #region time
        AndroidTimePicker(
          value: time.value,
          min: const .new(hours: 9),
          max: const .new(hours: 18),
          minuteStep: 15,
          onChanged: (v) {
            if (v != null) time.value = v;
          },
        ),
        // #endregion time
        Text(
          "${day.value.month}/${day.value.day} ${time.value.inHours}:${(time.value.inMinutes % 60).toString().padLeft(2, '0')}",
        ),
      ],
    );
  }
}
