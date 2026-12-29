import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Search and select.
@Preview(name: 'Search and select', group: 'Material 2', size: .new(640, 398))
Widget m2Select() => const M2StartExample(child: M2SelectExample());

/// Search cities and select multiple travel modes.
class M2SelectExample extends HookWidget {
  const M2SelectExample({super.key});

  @override
  Widget build(BuildContext context) {
    final city = useState<String?>(null);
    final travel = useState<List<String>>(const []);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        // #region usage
        M2Select<String>(
          searchable: true,
          clearable: true,
          placeholder: 'Find a city',
          value: city.value,
          onChanged: (v) => city.value = v,
          options: const [
            .new(value: 'Bath'),
            .new(value: 'Norwich'),
            .new(value: 'York'),
          ],
        ),
        // #endregion usage
        // #region multi
        M2Select<String>.multi(
          placeholder: 'Travel by',
          max: 2,
          values: travel.value,
          onValuesChanged: (v) => travel.value = v,
          options: const [
            .new(value: 'Rail'),
            .new(value: 'Air'),
            .new(value: 'Car'),
          ],
        ),
        // #endregion multi
        Text([city.value ?? 'Any city', ...travel.value].join(' · ')),
      ],
    );
  }
}
