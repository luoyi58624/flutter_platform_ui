import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Group notification settings on a card.
class M2SettingsExample extends StatefulWidget {
  const M2SettingsExample({super.key});

  @override
  State<M2SettingsExample> createState() => _M2SettingsExampleState();
}

class _M2SettingsExampleState extends State<M2SettingsExample> {
  bool enabled = true;
  bool sound = false;

  @override
  Widget build(BuildContext context) => M2Card(
    child: Column(
      mainAxisSize: .min,
      children: [
        M2Switch.tile(
          title: 'Alerts',
          subtitle: enabled ? 'On' : 'Paused',
          value: enabled,
          onChanged: (v) => setState(() => enabled = v),
        ),
        const M2Divider(),
        M2ListGroup(
          children: [
            M2ListTile(
              leading: Icons.volume_up,
              title: 'Sound',
              disabled: !enabled,
              trailing: M2Switch(
                disabled: !enabled,
                value: sound,
                onChanged: (v) => setState(() => sound = v),
              ),
            ),
            M2ListTile(
              leading: Icons.notifications,
              title: 'Unread',
              trailing: '3',
            ),
          ],
        ),
      ],
    ),
  );
}
