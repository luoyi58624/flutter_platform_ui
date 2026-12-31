import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Keep the day valid when changing the month or year.
@Preview(name: 'Trip date', group: 'iOS', size: .new(640, 354))
Widget iosDatePicker() =>
    const IosStartExample(version: .ios26, child: _TripDate());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosDatePicker()));
}

class _TripDate extends HookWidget {
  const _TripDate();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final date = useState(DateTime(2024, 2, 29));
    return SizedBox(
      width: 322,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Div(
            style: .new(
              color: Div.of(context).primary,
              fontWeight: .w600,
              fontSize: 18,
            ),
            child: date.value.toIso8601String().split('T').first,
          ),
          Row(
            children: [
              for (final label in const ['Year', 'Month', 'Day'])
                Expanded(
                  child: Center(
                    child: Div(style: const .new(fontSize: 13), child: label),
                  ),
                ),
            ],
          ),
          CupertinoDatePicker(
            modelValue: date,
            minimumDate: .new(2022, 4, 15),
            maximumDate: .new(2028, 10, 20),
            labels: (year: 'Year', month: 'Month', day: 'Day'),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
