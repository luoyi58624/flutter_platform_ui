import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// File actions.
@Preview(name: 'File actions', group: 'Material 2', size: .new(640, 384))
Widget m2Menus() => const M2StartExample(child: M2MenusExample());

/// Share file commands across menus.
class M2MenusExample extends HookWidget {
  const M2MenusExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region commands
    final starred = useState(false);

    final actions = <MenuItem>[
      M2MenuItem(
        title: starred.value ? 'Unstar' : 'Star',
        leading: Icons.star,
        onPressed: () => starred.value = !starred.value,
      ),
      const M2MenuItem.divider(),
      const M2MenuItem(title: 'Print', disabled: true),
    ];
    // #endregion commands

    // #region usage
    return Column(
      mainAxisSize: .min,
      children: [
        M2MenuBar(
          items: [M2MenuItem(title: 'File', children: actions)],
        ),
        M2ContextMenu(
          getMenus: () => actions,
          child: M2ListTile(
            leading: starred.value ? Icons.star : Icons.star_border,
            title: 'Trip.pdf',
            trailing: M2PopupMenu(
              getMenus: () => actions,
              child: const M2IconButton(
                icon: Icons.more_vert,
                tooltip: 'File actions',
              ),
            ),
          ),
        ),
        const M2Divider(),
        M2Menu(items: actions, autofocus: false),
      ],
    );
    // #endregion usage
  }
}
