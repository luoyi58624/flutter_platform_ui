import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Edit a travel class in a sheet and choose a connected route.
@Preview(name: 'Picker fields and routes', group: 'iOS', size: .new(396, 538))
Widget iosPickerField() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(child: _Route()),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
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
        CupertinoFormSection.insetGrouped(
          header: 'Journey',
          children: [
            CupertinoFormRow(
              prefix: 'Class',
              child: CupertinoPickerField<String>(
                modelValue: cabin,
                cancelText: 'Cancel',
                confirmText: 'Done',
                items: const [
                  .new(value: 'Standard'),
                  .new(value: 'First'),
                ],
              ),
            ),
            CupertinoFormRow(
              prefix: 'Departure',
              child: CupertinoTimePickerField(
                value: const .new(hours: 9, minutes: 15),
                cancelText: 'Cancel',
                confirmText: 'Done',
                minuteInterval: 15,
                labels: const .new(hour: 'Hour', minute: 'Minute'),
              ),
            ),
          ],
        ),
        CupertinoMultiPicker<String>(
          modelValue: stops,
          semanticLabels: const ['Country', 'City'],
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
