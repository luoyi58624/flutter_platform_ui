import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Choice controls.
@Preview(name: 'Choice controls', group: 'Material 2', size: .new(640, 410))
Widget m2Choices() => const AndroidStartExample(child: AndroidChoicesExample());

/// Combine radio buttons, checkboxes and tags.
class AndroidChoicesExample extends HookWidget {
  const AndroidChoicesExample({super.key});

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
        AndroidGroupBox(
          title: 'Join',
          child: RadioGroup<String>(
            value: mode.value,
            onChanged: (v) {
              if (v != null) mode.value = v;
            },
            child: const Wrap(
              children: [
                Radio<String>(value: 'Online', label: 'Online'),
                Radio<String>(value: 'Local', label: 'Local'),
              ],
            ),
          ),
        ),
        // #endregion usage
        // #region checks
        CheckboxGroup<String>(
          value: topics.value,
          onChanged: (v) => topics.value = v,
          child: const Wrap(
            children: [
              Checkbox(value: 'Design', label: 'Design'),
              Checkbox(value: 'Code', label: 'Code'),
            ],
          ),
        ),
        // #endregion checks
        // #region tags
        AndroidTagGroup<String>(
          value: days.value,
          max: 2,
          onChanged: (v) => days.value = v,
          child: const Wrap(
            spacing: 6,
            children: [
              AndroidTag(label: 'Fri'),
              AndroidTag(label: 'Sat'),
              AndroidTag(label: 'Sun'),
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
