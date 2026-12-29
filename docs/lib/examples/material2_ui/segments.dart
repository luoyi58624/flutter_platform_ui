import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Independent picker columns with a disabled option.
@Preview(
  name: 'Independent picker columns with a disabled option',
  group: 'Material 2',
  size: .new(640, 310),
)
Widget m2Segments() => const M2StartExample(child: M2SegmentsExample());

/// Independent picker columns with a disabled option.
class const M2SegmentsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final slot = useState<List<String>>(const ['Mon', 'AM']);

    return Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        M2Picker<String>(
          visibleItemCount: 3,
          itemExtent: 42,
          value: slot.value,
          columns: const [
            [
              .new(value: 'Mon'),
              .new(value: 'Tue', disabled: true),
              .new(value: 'Wed'),
            ],
            [.new(value: 'AM'), .new(value: 'PM')],
          ],
          onChanged: (v) => slot.value = v,
        ),
        Text(slot.value.join(' / ')),
      ],
    );
    // #endregion usage
  }
}
