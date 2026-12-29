import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Notification settings.
@Preview(
  name: 'Notification settings',
  group: 'Material 2',
  size: .new(640, 324),
)
Widget m2Settings() => const M2StartExample(child: M2SettingsExample());

/// Group notification settings on a card.
class M2SettingsExample extends HookWidget {
  const M2SettingsExample({super.key});

  @override
  Widget build(BuildContext context) {
    final enabled = useState(true);
    final sound = useState(false);

    return M2Card(
      child: Column(
        mainAxisSize: .min,
        children: [
          // #region usage
          M2Switch.tile(
            title: 'Alerts',
            subtitle: enabled.value ? 'On' : 'Paused',
            value: enabled.value,
            onChanged: (v) => enabled.value = v,
          ),
          // #endregion usage
          const M2Divider(),
          // #region list
          M2ListGroup(
            children: [
              M2ListTile(
                leading: Icons.volume_up,
                title: 'Sound',
                disabled: !enabled.value,
                trailing: M2Switch(
                  disabled: !enabled.value,
                  value: sound.value,
                  onChanged: (v) => sound.value = v,
                ),
              ),
              M2ListTile(
                leading: Icons.notifications,
                title: 'Unread',
                trailing: '3',
              ),
            ],
          ),
          // #endregion list
        ],
      ),
    );
  }
}
