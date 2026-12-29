import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Grouped menu with nested commands.
@Preview(
  name: 'Grouped menu with nested commands',
  group: 'Material 2',
  size: .new(640, 326),
)
Widget m2MenuList() => const M2StartExample(child: M2MenuListExample());

/// Grouped menu with nested commands.
class const M2MenuListExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final action = useState('Ready');

    return SizedBox(
      width: 220,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          // #region usage
          M2Menu(
            autofocus: false,
            items: [
              const M2MenuItem.group(title: 'Document'),
              M2MenuItem(
                title: 'Save',
                onPressed: () => action.value = 'Saved',
              ),
              M2MenuItem(
                title: 'Export',
                children: [
                  for (final ext in ['PDF', 'PNG'])
                    M2MenuItem(
                      title: ext,
                      onPressed: () => action.value = 'Export: $ext',
                    ),
                ],
              ),
              const M2MenuItem.divider(),
              const M2MenuItem(title: 'Delete', disabled: true),
            ],
          ),
          // #endregion usage
          Text(action.value),
        ],
      ),
    );
  }
}
