import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Enter or choose a preset.
@Preview(
  name: 'Enter or choose a preset',
  group: 'Windows',
  size: .new(640, 306),
)
Widget winSimpleCombo() => const WinStartExample(child: WinComboExample());

/// Accept a preset or keep a new value after submission.
class const WinComboExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final location = useState('Home');
    final saved = useState('Home');

    return SizedBox(
      width: 260,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          // #region usage
          SizedBox(
            height: 160,
            child: WinSimpleComboBox(
              value: location.value,

              semanticLabel: 'Location',
              options: [
                for (final place in [
                  'Home',
                  'Hotel',
                  'Office',
                  'Studio',
                  'Train',
                ])
                  .new(value: place),
              ],
              onChanged: (v) => location.value = v,
              onSubmitted: (v) => saved.value = v,
            ),
          ),
          // #endregion usage
          Text(
            'Saved: ${saved.value}',
            style: const .new(maxLines: 1, textOverflow: .ellipsis),
          ),
        ],
      ),
    );
  }
}
