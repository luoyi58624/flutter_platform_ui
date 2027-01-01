import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/base_widgets.dart'
    show ContextMenu, MenuBar, Tokens;
import 'package:core_widgets/cores.dart' show Div, MenuItem;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Share a command list with a context menu.
@Preview(
  name: 'Share a command list with a context menu',
  group: 'Base widgets',
  size: .new(640, 346),
)
Widget baseMenu() => const CoreExample(child: BaseMenuExample());

/// Share a command list with a context menu.
class const BaseMenuExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region commands
    final saved = useState(false);

    final items = <MenuItem>[
      .new(
        title: saved.value ? 'Unsave' : 'Save',
        onPressed: () => saved.value = !saved.value,
      ),
      const .divider(),
      const .new(title: 'Print', disabled: true),
    ];
    // #endregion commands

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        MenuBar(
          items: [.new(title: 'File', children: items)],
          style: .new(
            vars: {
              Tokens.menuBarItem: const Style(
                padding: .all(9),
                onHover: .new(opacity: .65),
              ),
            },
          ),
        ),
        ContextMenu(
          getMenus: () => items,
          child: Div(
            style: .new(
              width: 340,
              height: 148,
              alignment: .center,
              borderRadius: .circular(12),
              bgColor: const .new(0xffebf2fe),
              color: const .new(0xff244787),
            ),
            child: saved.value ? 'Saved' : 'Right-click here',
          ),
        ),
        // #endregion usage
      ],
    );
  }
}
