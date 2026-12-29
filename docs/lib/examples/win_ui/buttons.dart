import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Compare standard buttons, commands and repeat actions.
class WinButtonsExample extends HookWidget {
  const WinButtonsExample({super.key});

  @override
  Widget build(BuildContext context) {
    final copies = useState(1);
    final sent = useState<int?>(null);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          crossAxisAlignment: .center,
          spacing: 10,
          children: [
            WinRepeatButton(
              semanticLabel: 'Less',
              onPressed: copies.value > 1 ? () => copies.value-- : null,
              child: const WinIcon(.remove),
            ),
            Text('${copies.value}'),
            WinRepeatButton(
              semanticLabel: 'More',
              onPressed: () => copies.value++,
              child: const WinIcon(.add),
            ),
            WinCommandButton(
              tooltip: 'Reset',
              onPressed: () => copies.value = 1,
              child: const WinIcon(.undo),
            ),
          ],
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
  }
}
