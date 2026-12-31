import 'package:core_widgets/cores.dart' show Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Choose a fare, extras and a passenger count.
@Preview(name: 'Ticket options', group: 'iOS', size: .new(396, 568))
Widget iosChoice() => const IosApp(
  initialRoute: '/',
  home: IosPageScaffold(child: _Ticket()),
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
    final extras = useState(['bag']);
    final seats = useState(2.0);

    return Scroll(
      spacing: 12,
      padding: const .symmetric(vertical: 12),
      children: [
        IosFormSection.insetGrouped(
          header: 'Fare',
          children: [
            IosRadioGroup<String>(
              modelValue: fare,
              items: const [
                .new(value: 'basic', label: 'Basic'),
                .new(value: 'flex', label: 'Flex', subtitle: 'Free changes'),
              ],
            ),
          ],
        ),
        IosFormSection.insetGrouped(
          header: 'Extras',
          children: [
            IosCheckbox(
              label: 'Select all',
              value: extras.value.length == 2,
              indeterminate: extras.value.length == 1,
              onChanged: (checked) =>
                  extras.value = checked ? ['bag', 'meal'] : [],
            ),
            IosCheckboxGroup<String>(
              modelValue: extras,
              items: const [
                .new(value: 'bag', label: 'Bag'),
                .new(value: 'meal', label: 'Meal'),
              ],
            ),
          ],
        ),
        IosListSection.insetGrouped(
          header: 'Passengers',
          children: [
            IosListTile(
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
