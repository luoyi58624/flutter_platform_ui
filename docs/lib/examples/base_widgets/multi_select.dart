import 'package:core_widgets/base_widgets.dart' show Select;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Search and select up to two places.
@Preview(
  name: 'Search and select up to two places',
  group: 'Base widgets',
  size: .new(640, 368),
)
Widget baseMultiSelect() => const CoreExample(child: BaseMultiSelectExample());

/// Search and select up to two places.
class const BaseMultiSelectExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final cities = useState<List<String>>(const ['York']);

    return SizedBox(
      width: 290,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          CitySelect(
            options: const ['York', 'Bath', 'Ely', 'Leeds', 'Dover'],
            max: 2,
            values: cities.value,
            onChanged: (citiesList) => cities.value = citiesList,
          ),
          Div(child: 'Stops: ${cities.value.length} / 2'),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// A searchable multi-select with a custom panel and selected rows.
class const CitySelect({
  super.key,
  required final List<String> options,
  required final int max,
  required final List<String> values,
  required final ValueChanged<List<String>> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Select<String>.multi(
    values: values,
    max: max,
    searchable: true,
    clearable: true,
    placeholder: 'Add cities',
    transition: const .slide(),
    options: [for (final city in options) .new(value: city)],
    style: .new(
      padding: const .all(10),
      borderRadius: .circular(8),
      color: const .new(0xff22475d),
      bgColor: const .new(0xffe5f4fb),
    ),
    panelStyle: const .new(
      maxHeight: 138,
      bgColor: .new(0xfff1f8fc),
      color: .new(0xff23455e),
    ),
    optionStyle: const .new(
      minHeight: 36,
      padding: .symmetric(horizontal: 10),
      onSelected: .new(bgColor: .new(0xffc4e6f8)),
    ),
    onValuesChanged: onChanged,
  );
}
// #endregion implementation
