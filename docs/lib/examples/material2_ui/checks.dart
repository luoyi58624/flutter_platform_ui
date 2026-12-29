import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Select all with a mixed state.
class const M2ChecksExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const sources = ['Mail', 'Tasks', 'Notes'];
    final selected = useState(const {'Mail'});

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        M2Checkbox<bool>.toggle(
          label: 'Select all',
          controlled: true,
          value: selected.value.length == sources.length,
          indeterminate:
              selected.value.isNotEmpty &&
              selected.value.length < sources.length,
          onChanged: (v) {
            selected.value = v ? sources.toSet() : {};
          },
        ),
        for (final source in sources)
          M2Checkbox<bool>.toggle(
            label: source,
            controlled: true,
            value: selected.value.contains(source),
            onChanged: (v) {
              selected.value = v
                  ? {...selected.value, source}
                  : ({...selected.value}..remove(source));
            },
          ),
      ],
    );
    // #endregion usage
  }
}
