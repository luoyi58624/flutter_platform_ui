import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Backup options.
@Preview(name: 'Backup options', group: 'Windows', size: .new(640, 338))
Widget winOptions() => const WinStartExample(child: WinOptionsExample());

/// Group mutually exclusive settings.
class WinOptionsExample extends HookWidget {
  const WinOptionsExample({super.key});

  @override
  Widget build(BuildContext context) {
    final expanded = useState(true);
    final copies = useState(false);
    final mode = useState('Local');

    return WinGroupBox(
      title: 'Backup',
      child: Column(
        mainAxisSize: .min,
        children: [
          // #region usage
          WinExpander(
            title: 'Location',
            detail: mode.value,
            expanded: expanded.value,
            onChanged: (v) => expanded.value = v,
            child: Wrap(
              children: [
                for (final name in ['Local', 'Cloud'])
                  Radio.toggle(
                    toggleable: false,
                    label: name,
                    value: mode.value == name,
                    onChanged: (_) => mode.value = name,
                  ),
              ],
            ),
          ),
          // #endregion usage
          // #region checks
          Checkbox.toggle(
            label: 'Keep last version',
            value: copies.value,
            onChanged: (v) => copies.value = v,
          ),
          // #endregion checks
        ],
      ),
    );
  }
}
