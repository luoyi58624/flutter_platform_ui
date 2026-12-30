import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Page navigation.
@Preview(name: 'Page navigation', group: 'Material 2', size: .new(640, 318))
Widget m2Navigation() =>
    const AndroidStartExample(child: AndroidNavigationExample());

/// Switch pages with top and bottom bars.
class AndroidNavigationExample extends HookWidget {
  const AndroidNavigationExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final index = useState(0);

    return Scaffold(
      appBar: AndroidAppBar(
        title: index.value == 0 ? 'Inbox' : 'Starred',
        ignoreStatusBar: true,
        actions: [
          AndroidMoreButton(
            builder: (context) => AndroidListTile(
              title: 'Inbox',
              onTap: (_) {
                Popup.of(context).close();
                index.value = 0;
              },
            ),
          ),
        ],
      ),
      body: Center(
        child: Text(index.value == 0 ? '3 unread messages' : 'No stars yet'),
      ),
      footer: AndroidBottomTabBar(
        selectedIndex: index.value,
        onChanged: (i) => index.value = i,
        children: const [
          .new(icon: Icons.mail, label: 'Mail'),
          .new(icon: Icons.star, label: 'Star'),
        ],
      ),
    );
    // #endregion usage
  }
}
