import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useState, useValueNotifier;
import 'package:ios_ui/ios_ui.dart';

/// Edit a travel class in a sheet and choose a connected route.
@Preview(name: 'Picker fields and routes', group: 'iOS', size: .new(396, 538))
Widget iosPickerField() => const IosApp(
  initialRoute: '/',
  home: Scaffold(body: _Route()),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosPickerField()));
}

class _Route extends HookWidget {
  const _Route();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final cabin = useState<String?>('Standard');
    final stops = useState(['Japan', 'Kyoto']);
    return Scroll(
      padding: const .symmetric(vertical: 12, horizontal: 8),
      spacing: 12,
      children: [
        IosFormSection.insetGrouped(
          header: 'Journey',
          children: [
            FormItem(
              label: 'Class',
              child: IosPickerField<String>(
                modelValue: cabin,
                cancelText: 'Cancel',
                confirmText: 'Done',
                items: const [
                  .new(value: 'Standard'),
                  .new(value: 'First'),
                ],
              ),
            ),
            FormItem(
              label: 'Departure',
              child: TimePicker(
                modelValue: useValueNotifier<Duration?>(
                  const .new(hours: 9, minutes: 15),
                ),
                cancelText: 'Cancel',
                confirmText: 'Done',
                minuteStep: 15,
                style: .new(
                  vars: {
                    Tokens.picker: IosPickerThemeData(
                      labels: const .new(hour: 'Hour', minute: 'Minute'),
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
        Picker<String>(
          modelValue: stops,
          columnLabels: const ['Country', 'City'],
          visibleItemCount: 3,
          options: const [
            .new(
              value: 'Japan',
              children: [
                .new(value: 'Kyoto'),
                .new(value: 'Osaka'),
              ],
            ),
            .new(
              value: 'Italy',
              children: [
                .new(value: 'Milan'),
                .new(value: 'Rome'),
              ],
            ),
          ],
        ),
        Center(child: Div(child: '${stops.value.last} · ${cabin.value}')),
      ],
    );
    // #endregion usage
  }
}
