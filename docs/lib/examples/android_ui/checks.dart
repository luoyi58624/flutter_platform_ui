import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useValueNotifier;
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
    return CheckboxGroup<String>(
      modelValue: useValueNotifier<List<String>>(const ['Mail']),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          const Checkbox.indeterminate(sources, label: 'Select all'),
          for (final source in sources) Checkbox(value: source, label: source),
        ],
      ),
    );
    // #endregion usage
  }
}
