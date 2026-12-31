import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Adaptive command bar with overflow.
@Preview(
  name: 'Adaptive command bar with overflow',
  group: 'Windows',
  size: .new(640, 226),
)
Widget winCommands() => const WinStartExample(child: WinCommandsExample());

/// Adaptive command bar with overflow.
class const WinCommandsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final last = useState('No action');
    final narrow = useState(true);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        // #region toggle
        WinSwitch(
          label: 'Compact',
          value: narrow.value,
          onChanged: (v) => narrow.value = v,
        ),
        // #endregion toggle
        // #region usage
        SizedBox(
          width: narrow.value ? 100 : 228,
          child: WinCommandBar(
            moreLabel: 'More',
            commands: [
              for (final (title, symbol) in <(String, WinSymbol)>[
                ('New', .add),
                ('Undo', .undo),
                ('Delete', .delete),
                ('Copy', .copy),
              ])
                .new(
                  label: title,
                  icon: WinIcon(symbol),
                  onPressed: () => last.value = title,
                ),
            ],
            secondary: [
              .new(title: 'Reset', onPressed: () => last.value = 'No action'),
            ],
          ),
        ),
        // #endregion usage
        Text(last.value),
      ],
    );
  }
}
