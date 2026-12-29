import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Quick actions and a teaching tip.
class const WinFlyoutExample({super.key}) extends StatefulWidget {
  @override
  State<WinFlyoutExample> createState() => _WinFlyoutExampleState();
}

class _WinFlyoutExampleState extends State<WinFlyoutExample> {
  bool sync = false;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      WinFlyout(
        width: 196,
        showTail: true,
        trigger: (_, f) =>
            WinButton(onTap: (_) => f.toggle(), child: 'Sync options'),
        builder: (_, f) => Column(
          mainAxisSize: .min,
          spacing: 10,
          children: [
            Text(sync ? 'Sync is on' : 'Sync is off'),
            WinButton(
              primary: true,
              onTap: (_) {
                setState(() => sync = !sync);
                f.close();
              },
              child: sync ? 'Pause' : 'Enable',
            ),
          ],
        ),
      ),
      WinTeachingTip(
        title: 'Cloud backup',
        message: 'Sync a copy after each edit.',
        closeLabel: 'Close',
        trigger: (_, f) =>
            WinHyperlink('How does it work?', onPressed: f.toggle),
      ),
      Text(sync ? 'Connected' : 'Offline'),
    ],
  );
}
