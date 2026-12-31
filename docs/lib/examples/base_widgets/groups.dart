import 'package:core_widgets/base_widgets.dart'
    show Checkbox, CheckboxGroup, Radio, RadioGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../cores/start.dart' show CoreExample;

/// Single choice and limited checkboxes.
@Preview(
  name: 'Single choice and limited checkboxes',
  group: 'Base widgets',
  size: .new(640, 238),
)
Widget baseGroups() => const CoreExample(child: BaseGroupsExample());

/// Single choice and limited checkboxes.
class const BaseGroupsExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        const RadioChips(options: ['Air', 'Rail', 'Bus'], value: 'Air'),
        const CheckboxChips(
          options: ['Bag', 'Meal', 'Wi-Fi'],
          values: ['Bag'],
          max: 2,
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Present a single choice as chips.
class const RadioChips({
  super.key,
  required final String value,
  required final List<String> options,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RadioGroup<String>(
    value: value,
    child: Builder(
      builder: (context) {
        final group = RadioGroup.of(context);
        return Wrap(
          spacing: 8,
          children: [
            for (final name in options)
              Radio(
                grouped: true,
                value: group.modelValue == name,
                onChanged: (_) => group.modelValue = name,
                builder: (c) =>
                    ChoiceChip(label: name, selected: Div.of(c).isSelected),
              ),
          ],
        );
      },
    ),
  );
}

/// Share a selection limit across chips.
class const CheckboxChips({
  super.key,
  required final List<String> values,
  required final int max,
  required final List<String> options,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CheckboxGroup<String>(
    value: values,
    max: max,
    child: Builder(
      builder: (context) {
        final group = CheckboxGroup.of(context);
        return Wrap(
          spacing: 8,
          children: [
            for (final name in options)
              Checkbox(
                grouped: true,
                value: group.hasElement(name),
                onChanged: (_) => group.toggleElement(name),
                builder: (_, checked) =>
                    ChoiceChip(label: name, selected: checked == true),
              ),
          ],
        );
      },
    ),
  );
}

/// Share the chip surface between both selection modes.
class const ChoiceChip({
  super.key,
  required final String label,
  required final bool selected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 12, vertical: 9),
      borderRadius: .circular(16),
      bgColor: .new(selected ? 0xff285ac9 : 0xffeaf0ff),
      color: .new(selected ? 0xffffffff : 0xff264675),
    ),
    child: label,
  );
}
// #endregion implementation
