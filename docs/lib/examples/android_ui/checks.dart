import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Select all with a mixed state.
@Preview(
  name: 'Select all with a mixed state',
  group: 'Material 2',
  size: .new(640, 282),
)
Widget m2Checks() => const AndroidStartExample(child: AndroidChecksExample());

/// Select all with a mixed state.
class const AndroidChecksExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const sources = ['Mail', 'Tasks', 'Notes'];
    final selected = useState(const {'Mail'});

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        AndroidCheckbox<bool>.toggle(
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
          AndroidCheckbox<bool>.toggle(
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
