import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Linked columns.
@Preview(name: 'Linked columns', group: 'Material 2', size: .new(640, 376))
Widget m2Picker() => const M2StartExample(child: M2PickerExample());

/// Link the city column to the region.
class M2PickerExample extends HookWidget {
  const M2PickerExample({super.key});

  @override
  Widget build(BuildContext context) {
    final path = useState('West / Bath');

    return Column(
      mainAxisSize: .min,
      spacing: 10,
      children: [
        // #region usage
        M2Picker<String>(
          columnLabels: const ['Region', 'City'],
          options: const [
            .new(
              value: 'West',
              children: [
                .new(value: 'Bath'),
                .new(value: 'Bristol'),
              ],
            ),
            .new(
              value: 'East',
              children: [
                .new(value: 'Ely'),
                .new(value: 'Norwich'),
              ],
            ),
          ],
          onChanged: (values) => path.value = values.join(' / '),
        ),
        // #endregion usage
        Text(path.value),
      ],
    );
  }
}
