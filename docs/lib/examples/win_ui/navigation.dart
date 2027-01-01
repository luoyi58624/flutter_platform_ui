import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Navigation and profile.
@Preview(name: 'Navigation and profile', group: 'Windows', size: .new(640, 332))
Widget winNavigation() => const WinStartExample(child: WinNavigationExample());

/// Adapt the sidebar and view account details.
class WinNavigationExample extends HookWidget {
  const WinNavigationExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final page = useState('Profile');

    return WinNavigationView<String>(
      value: page.value,
      paneWidth: 170,
      collapseAt: 420,
      onChanged: (v) => page.value = v,
      items: const [
        .new(value: 'Profile', label: 'Profile', leading: WinIcon(.person)),
        .new(
          value: 'Alerts',
          label: 'Alerts',
          leading: WinIcon(.bell),
          trailing: Badge(value: 3),
        ),
      ],
      child: Center(
        child: page.value == 'Profile'
            ? WinNavigationTile(
                title: 'Lin',
                description: 'View alerts',
                icon: const WinPersonPicture(name: 'Lin'),
                onPressed: () => page.value = 'Alerts',
              )
            : const Text('3 unread alerts'),
      ),
    );
    // #endregion usage
  }
}
