import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Buttons and repeat.
@Preview(name: 'Buttons and repeat', group: 'Windows', size: .new(640, 294))
Widget winButtons() => const WinStartExample(child: WinButtonsExample());

/// Compare standard buttons, commands and repeat actions.
class WinButtonsExample extends HookWidget {
  const WinButtonsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final copies = useState(1);
    final sent = useState<int?>(null);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        CopyStepper(
          value: copies.value,
          onChanged: (next) => copies.value = next,
        ),
        WinTooltip(
          message: 'Demo only',
          child: WinButton(
            primary: true,
            child: 'Print',
            onTap: (_) => sent.value = copies.value,
          ),
        ),
        if (sent.value != null)
          WinInfoBar(
            'Sent: ${sent.value}',
            severity: .success,
            onClose: () => sent.value = null,
          ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Repeat a step while the button is held and reset to one copy.
class const CopyStepper({
  super.key,
  required final int value,
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: .center,
    spacing: 10,
    children: [
      WinRepeatButton(
        semanticLabel: 'Less',
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        child: const WinIcon(.remove),
      ),
      Text('$value'),
      WinRepeatButton(
        semanticLabel: 'More',
        onPressed: () => onChanged(value + 1),
        child: const WinIcon(.add),
      ),
      WinCommandButton(
        tooltip: 'Reset',
        onPressed: () => onChanged(1),
        child: const WinIcon(.undo),
      ),
    ],
  );
}
// #endregion implementation
