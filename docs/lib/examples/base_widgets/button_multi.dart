import 'package:core_widgets/base_widgets.dart' show ButtonGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Limit multiple selections and style each item.
@Preview(
  name: 'Limit multiple selections and style each item',
  group: 'Base widgets',
  size: .new(640, 242),
)
Widget baseButtonMulti() => const CoreExample(child: BaseButtonMultiExample());

/// Limit multiple selections and style each item.
class const BaseButtonMultiExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final tags = useState<List<String>>(const ['UI']);

    return Column(
      mainAxisSize: .min,
      spacing: 20,
      children: [
        FilterButtons(
          options: const ['UI', 'Web', 'API'],
          values: tags.value,
          min: 1,
          max: 2,
          onChanged: (next) => tags.value = next,
        ),
        Div(child: 'Filter: ${tags.value.join(" + ")}'),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Apply the same selection limits to input and visual feedback.
class const FilterButtons({
  super.key,
  required final List<String> options,
  required final List<String> values,
  required final int min,
  required final int max,
  required final ValueChanged<List<String>> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ButtonGroup<List<String>>.multi(
    value: values,
    min: min,
    max: max,
    onChanged: onChanged,
    children: [for (final tag in options) .new(value: tag, label: tag)],
    itemStyle: .new(
      width: 62,
      height: 38,
      bgColor: .new(0xffefebff),
      color: .new(0xff5541ac),
      onSelected: .new(bgColor: .new(0xff5541ac), color: .new(0xffffffff)),
      onDisabled: .new(opacity: .55),
      borderRadius: .circular(9),
    ),
  );
}
// #endregion implementation
