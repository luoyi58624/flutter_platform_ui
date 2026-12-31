import 'package:core_widgets/cores.dart' show Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Choose a fare, extras and a passenger count.
@Preview(name: 'Ticket options', group: 'iOS', size: .new(396, 568))
Widget iosChoice() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(child: _Ticket()),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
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
        CupertinoFormSection.insetGrouped(
          header: 'Fare',
          children: [
            CupertinoRadioGroup<String>(
              modelValue: fare,
              items: const [
                .new(value: 'basic', label: 'Basic'),
                .new(value: 'flex', label: 'Flex', subtitle: 'Free changes'),
              ],
            ),
          ],
        ),
        CupertinoFormSection.insetGrouped(
          header: 'Extras',
          children: [
            CupertinoCheckbox(
              label: 'Select all',
              value: extras.value.length == 2,
              indeterminate: extras.value.length == 1,
              onChanged: (checked) =>
                  extras.value = checked ? ['bag', 'meal'] : [],
            ),
            CupertinoCheckboxGroup<String>(
              modelValue: extras,
              items: const [
                .new(value: 'bag', label: 'Bag'),
                .new(value: 'meal', label: 'Meal'),
              ],
            ),
          ],
        ),
        CupertinoListSection.insetGrouped(
          header: 'Passengers',
          children: [
            CupertinoListTile(
              title: '${seats.value.toInt()}',
              trailing: CupertinoStepper(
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
