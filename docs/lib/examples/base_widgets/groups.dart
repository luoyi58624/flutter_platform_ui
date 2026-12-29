import 'package:core_widgets/base_widgets.dart'
    show Checkbox, CheckboxGroup, Radio, RadioGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Single choice and limited checkboxes.
class const BaseGroupsExample({super.key}) extends StatefulWidget {
  @override
  State<BaseGroupsExample> createState() => _BaseGroupsExampleState();
}

class _BaseGroupsExampleState extends State<BaseGroupsExample> {
  Widget chip(String name, bool selected) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 12, vertical: 9),
      borderRadius: .circular(16),
      bgColor: .new(selected ? 0xff285ac9 : 0xffeaf0ff),
      color: .new(selected ? 0xffffffff : 0xff264675),
    ),
    child: name,
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 18,
    children: [
      RadioGroup<String>(
        value: 'Air',
        child: Builder(
          builder: (context) {
            final group = RadioGroup.of(context);
            return Wrap(
              spacing: 8,
              children: [
                for (final name in ['Air', 'Rail', 'Bus'])
                  Radio(
                    grouped: true,
                    value: group.modelValue == name,
                    onChanged: (_) => group.modelValue = name,
                    builder: (c) => chip(name, Div.of(c).isSelected),
                  ),
              ],
            );
          },
        ),
      ),
      CheckboxGroup<String>(
        value: const ['Bag'],
        max: 2,
        child: Builder(
          builder: (context) {
            final group = CheckboxGroup.of(context);
            return Wrap(
              spacing: 8,
              children: [
                for (final name in ['Bag', 'Meal', 'Wi-Fi'])
                  Checkbox(
                    grouped: true,
                    value: group.hasElement(name),
                    onChanged: (_) => group.toggleElement(name),
                    builder: (_, checked) => chip(name, checked == true),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}
