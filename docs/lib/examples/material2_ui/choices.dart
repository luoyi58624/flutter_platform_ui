import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Choice controls.
@Preview(name: 'Choice controls', group: 'Material 2', size: .new(640, 410))
Widget m2Choices() => const M2StartExample(child: M2ChoicesExample());

/// Combine radio buttons, checkboxes and tags.
class M2ChoicesExample extends HookWidget {
  const M2ChoicesExample({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = useState('Online');
    final topics = useState<List<String>>(const []);
    final days = useState<List<String>>(const []);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region usage
        M2GroupBox(
          title: 'Join',
          child: M2RadioGroup<String>(
            value: mode.value,
            onChanged: (v) {
              if (v != null) mode.value = v;
            },
            child: const Wrap(
              children: [
                M2Radio<String>(label: 'Online'),
                M2Radio<String>(label: 'Local'),
              ],
            ),
          ),
        ),
        // #endregion usage
        // #region checks
        M2CheckboxGroup<String>(
          value: topics.value,
          onChanged: (v) => topics.value = v,
          child: const Wrap(
            children: [
              M2Checkbox<String>(label: 'Design'),
              M2Checkbox<String>(label: 'Code'),
            ],
          ),
        ),
        // #endregion checks
        // #region tags
        M2TagGroup<String>(
          value: days.value,
          max: 2,
          onChanged: (v) => days.value = v,
          child: const Wrap(
            spacing: 6,
            children: [
              M2Tag(label: 'Fri'),
              M2Tag(label: 'Sat'),
              M2Tag(label: 'Sun'),
            ],
          ),
        ),
        // #endregion tags
        Text(
          [mode.value, ...topics.value, ...days.value].join(' · '),
          style: const .new(textAlign: .center),
        ),
      ],
    );
  }
}
