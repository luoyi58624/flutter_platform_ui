import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Browse months without changing a weekday booking.
@Preview(name: 'Weekday calendar', group: 'iOS', size: .new(386, 466))
Widget iosCalendar() => const IosApp(
  initialRoute: '/',
  home: Scaffold(
    body: Center(child: Scroll.single(child: _Dates())),
  ),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosCalendar()));
}

class _Dates extends HookWidget {
  const _Dates();

  static const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    // #region usage
    final day = useState(DateTime(2024, 2, 28));
    return Column(
      mainAxisSize: .min,
      spacing: 10,
      children: [
        IosCalendar(
          modelValue: day,
          minimumDate: DateTime(2023),
          maximumDate: DateTime(2030, 12, 31),
          style: .new(
            vars: {
              Tokens.picker: IosPickerThemeData(
                weekStart: 1,
                weekdayLabels: const ['S', 'M', 'T', 'W', 'T', 'F', 'S'],
                previousLabel: 'Previous month',
                nextLabel: 'Next month',
                monthLabelBuilder: (date) =>
                    '${months[date.month - 1]} ${date.year}',
              ),
            },
          ),

          selectableDayPredicate: (date) => date.weekday <= 5,
        ),
        Div(
          style: const .new(fontWeight: .w600, fontSize: 17),
          child: day.value.toIso8601String().split('T').first,
        ),
      ],
    );
    // #endregion usage
  }
}
