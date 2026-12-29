import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Adaptive command bar with overflow.
class const WinCommandsExample({super.key}) extends StatefulWidget {
  @override
  State<WinCommandsExample> createState() => _WinCommandsExampleState();
}

class _WinCommandsExampleState extends State<WinCommandsExample> {
  String last = 'No action';
  bool narrow = true;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      WinSwitch(
        label: 'Compact',
        value: narrow,
        onChanged: (v) => setState(() => narrow = v),
      ),
      SizedBox(
        width: narrow ? 100 : 228,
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
                onPressed: () => setState(() => last = title),
              ),
          ],
          secondary: [
            .new(
              title: 'Reset',
              onPressed: () => setState(() => last = 'No action'),
            ),
          ],
        ),
      ),
      Text(last),
    ],
  );
}
