import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Compare standard buttons, commands and repeat actions.
class WinButtonsExample extends StatefulWidget {
  const WinButtonsExample({super.key});

  @override
  State<WinButtonsExample> createState() => _WinButtonsExampleState();
}

class _WinButtonsExampleState extends State<WinButtonsExample> {
  int copies = 1;
  int? sent;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Wrap(
        crossAxisAlignment: .center,
        spacing: 10,
        children: [
          WinRepeatButton(
            semanticLabel: 'Less',
            onPressed: copies > 1 ? () => setState(() => copies--) : null,
            child: const WinIcon(.remove),
          ),
          Text('$copies'),
          WinRepeatButton(
            semanticLabel: 'More',
            onPressed: () => setState(() => copies++),
            child: const WinIcon(.add),
          ),
          WinCommandButton(
            tooltip: 'Reset',
            onPressed: () => setState(() => copies = 1),
            child: const WinIcon(.undo),
          ),
        ],
      ),
      WinTooltip(
        message: 'Demo only',
        child: WinButton(
          primary: true,
          child: 'Print',
          onTap: (_) => setState(() => sent = copies),
        ),
      ),
      if (sent != null)
        WinInfoBar(
          'Sent: $sent',
          severity: .success,
          onClose: () => setState(() => sent = null),
        ),
    ],
  );
}
