import 'package:core_widgets/base_widgets.dart' show ButtonGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Limit multiple selections and style each item.
class const BaseButtonMultiExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final tags = useState<List<String>>(const ['UI']);

    return Column(
      mainAxisSize: .min,
      spacing: 20,
      children: [
        ButtonGroup<String>.multi(
          values: tags.value,
          min: 1,
          max: 2,
          onValuesChanged: (v) => tags.value = v,
          items: [
            for (final tag in ['UI', 'Web', 'API'])
              .new(value: tag, child: tag),
          ],
          itemStyleBuilder: (_, item) => .new(
            width: 62,
            height: 38,
            bgColor: .new(item.selected ? 0xff5541ac : 0xffefebff),
            color: .new(item.selected ? 0xffffffff : 0xff5541ac),
            opacity: item.disabled ? .55 : 1,
            borderRadius: .circular(9),
          ),
        ),
        Div(child: 'Filter: ${tags.value.join(" + ")}'),
      ],
    );
  }
}
