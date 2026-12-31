import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// File menus.
@Preview(name: 'File menus', group: 'Windows', size: .new(640, 366))
Widget winMenus() => const WinStartExample(child: WinMenusExample());

/// Use file and context menus.
class WinMenusExample extends HookWidget {
  const WinMenusExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region commands
    final pinned = useState(false);

    final actions = <MenuItem>[
      .new(
        title: pinned.value ? 'Unpin' : 'Pin',
        onPressed: () => pinned.value = !pinned.value,
      ),
      const .divider(),
      const .new(title: 'Share', disabled: true),
    ];
    // #endregion commands

    // #region usage
    return Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        WinMenuBar(
          items: [.new(title: 'File', children: actions)],
        ),
        WinContextMenu(
          getItems: () => actions,
          child: WinListItem(
            title: 'Plan.txt',
            leading: const WinStockIcon(.text),
            trailing: WinMenuButton(
              tooltip: 'More',
              getItems: () => actions,
              child: const WinIcon(.more),
            ),
            subtitle: pinned.value ? 'Pinned' : 'Not pinned',
          ),
        ),
        WinPopupMenu(
          getItems: () => actions,
          child: const Text('File actions ▾'),
        ),
        WinMenu(items: actions, autofocus: false),
      ],
    );
    // #endregion usage
  }
}
