import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Notification settings.
@Preview(
  name: 'Notification settings',
  group: 'Material 2',
  size: .new(640, 324),
)
Widget m2Settings() =>
    const AndroidStartExample(child: AndroidSettingsExample());

/// Group notification settings on a card.
class AndroidSettingsExample extends HookWidget {
  const AndroidSettingsExample({super.key});

  @override
  Widget build(BuildContext context) {
    final enabled = useState(true);
    final sound = useState(false);

    return AndroidCard(
      child: Column(
        mainAxisSize: .min,
        children: [
          // #region usage
          Switch(
            labelBuilder: (indicator) => AndroidListTile(
              title: 'Alerts',
              subtitle: enabled.value ? 'On' : 'Paused',
              trailing: indicator,
            ),
            value: enabled.value,
            onChanged: (v) => enabled.value = v,
          ),
          // #endregion usage
          const AndroidDivider(),
          // #region list
          AndroidListGroup(
            children: [
              AndroidListTile(
                leading: Icons.volume_up,
                title: 'Sound',
                disabled: !enabled.value,
                trailing: Switch(
                  disabled: !enabled.value,
                  value: sound.value,
                  onChanged: (v) => sound.value = v,
                ),
              ),
              AndroidListTile(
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
