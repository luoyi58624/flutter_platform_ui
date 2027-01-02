import 'package:core_widgets/cores.dart' show Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useState, useValueNotifier;
import 'package:ios_ui/ios_ui.dart';

/// Choose a fare, extras and a passenger count.
@Preview(name: 'Ticket options', group: 'iOS', size: .new(396, 568))
Widget iosChoice() => const IosApp(
  initialRoute: '/',
  home: Scaffold(body: _Ticket()),
);

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosChoice()));
}

class _Ticket extends HookWidget {
  const _Ticket();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final fare = useState<String?>('flex');
    final seats = useState(2.0);

    return Scroll(
      spacing: 12,
      padding: const .symmetric(vertical: 12),
      children: [
        IosFormSection.insetGrouped(
          header: 'Fare',
          children: [
            RadioGroup<String>(
              modelValue: fare,
              child: const Column(
                crossAxisAlignment: .stretch,
                children: [
                  Radio(value: 'basic', label: 'Basic'),
                  Radio(value: 'flex', label: 'Flex\nFree changes'),
                ],
              ),
            ),
          ],
        ),
        CheckboxGroup<String>(
          modelValue: useValueNotifier<List<String>>(const ['bag']),
          child: IosFormSection.insetGrouped(
            header: 'Extras',
            children: const [
              Checkbox.indeterminate(['bag', 'meal'], label: 'Select all'),
              Column(
                crossAxisAlignment: .stretch,
                children: [
                  Checkbox(value: 'bag', label: 'Bag'),
                  Checkbox(value: 'meal', label: 'Meal'),
                ],
              ),
            ],
          ),
        ),
        IosListSection.insetGrouped(
          header: 'Passengers',
          children: [
            ListTile(
              title: '${seats.value.toInt()}',
              trailing: IosStepper(
                modelValue: seats,
                min: 1,
                max: 9,
                decreaseLabel: 'Remove passenger',
                increaseLabel: 'Add passenger',
              ),
            ),
          ],
        ),
      ],
    );
    // #endregion usage
  }
}
