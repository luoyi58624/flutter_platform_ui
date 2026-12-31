import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Compare a calendar time, a wall clock and a duration.
@Preview(name: 'Clocks and timers', group: 'iOS', size: .new(402, 394))
Widget iosTimePicker() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(
    child: Center(child: Scroll.single(child: _Clocks())),
  ),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosTimePicker()));
}

class _Clocks extends HookWidget {
  const _Clocks();

  static const labels = CupertinoTimePickerLabels(
    hour: 'h',
    minute: 'min',
    second: 's',
    period: 'Period',
    am: 'AM',
    pm: 'PM',
  );

  @override
  Widget build(BuildContext context) {
    // #region usage
    final mode = useState<int?>(0);
    final date = useState(DateTime(2026, 12, 31, 23, 45));
    final time = useState(const Duration(hours: 9, minutes: 30));
    final length = useState(const Duration(minutes: 25));
    final editor = switch (mode.value) {
      0 => CupertinoDatePicker(
        modelValue: date,
        mode: .dateAndTime,
        minimumDate: DateTime(2026, 12, 30),
        maximumDate: DateTime(2027, 1, 2, 18),
        minuteInterval: 15,
        labels: const (year: 'Year', month: 'Month', day: 'Date'),
        timeLabels: labels,
      ),
      1 => CupertinoTimePicker(
        modelValue: time,
        use24hFormat: false,
        minuteInterval: 5,
        labels: labels,
      ),
      _ => CupertinoTimerPicker(
        modelValue: length,
        minuteInterval: 5,
        secondInterval: 15,
        labels: labels,
      ),
    };
    // #endregion usage

    final result = switch (mode.value) {
      0 => date.value.toString().substring(0, 16),
      1 => time.value.toString().split('.').first,
      _ => length.value.toString().split('.').first,
    };
    return Padding(
      padding: const .symmetric(horizontal: 10),
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          CupertinoSegmentedControl<int>(
            modelValue: mode,
            items: const [
              .new(value: 0, child: 'Date'),
              .new(value: 1, child: 'Clock'),
              .new(value: 2, child: 'Timer'),
            ],
          ),
          editor,
          Div(
            style: const .new(fontWeight: .w600, fontSize: 17),
            child: result,
          ),
        ],
      ),
    );
  }
}
