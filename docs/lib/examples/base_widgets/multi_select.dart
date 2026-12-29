import 'package:core_widgets/base_widgets.dart' show Select;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Search and select up to two places.
class const BaseMultiSelectExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final cities = useState<List<String>>(const ['York']);

    return SizedBox(
      width: 290,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Select<String>.multi(
            values: cities.value,
            max: 2,
            searchable: true,
            clearable: true,
            placeholder: 'Add cities',
            menuMaxHeight: 138,
            optionExtent: 36,
            transition: const .slide(),
            options: [
              for (final city in ['York', 'Bath', 'Ely', 'Leeds', 'Dover'])
                .new(value: city),
            ],
            style: .new(
              padding: const .all(10),
              borderRadius: .circular(8),
              color: const .new(0xff22475d),
              bgColor: const .new(0xffe5f4fb),
            ),
            panelStyle: const .new(
              bgColor: .new(0xfff1f8fc),
              color: .new(0xff23455e),
            ),
            optionStyle: const .new(
              padding: .symmetric(horizontal: 10),
              onSelected: .new(bgColor: .new(0xffc4e6f8)),
            ),
            onValuesChanged: (v) => cities.value = v,
          ),
          Div(child: 'Stops: ${cities.value.length} / 2'),
        ],
      ),
    );
  }
}
