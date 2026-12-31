import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// File actions.
@Preview(name: 'File actions', group: 'Material 2', size: .new(640, 384))
Widget m2Menus() => const AndroidStartExample(child: AndroidMenusExample());

/// Share file commands across menus.
class AndroidMenusExample extends HookWidget {
  const AndroidMenusExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region commands
    final starred = useState(false);

    final actions = <MenuItem>[
      AndroidMenuItem(
        title: starred.value ? 'Unstar' : 'Star',
        leading: Icons.star,
        onPressed: () => starred.value = !starred.value,
      ),
      const AndroidMenuItem.divider(),
      const AndroidMenuItem(title: 'Print', disabled: true),
    ];
    // #endregion commands

    // #region usage
    return Column(
      mainAxisSize: .min,
      children: [
        AndroidMenuBar(
          items: [AndroidMenuItem(title: 'File', children: actions)],
        ),
        AndroidContextMenu(
          getMenus: () => actions,
          child: AndroidListTile(
            leading: starred.value ? Icons.star : Icons.star_border,
            title: 'Trip.pdf',
            trailing: AndroidPopupMenu(
              getMenus: () => actions,
              child: const AndroidIconButton(
                icon: Icons.more_vert,
                tooltip: 'File actions',
              ),
            ),
          ),
        ),
        const AndroidDivider(),
        AndroidMenu(items: actions, autofocus: false),
      ],
    );
    // #endregion usage
  }
}
