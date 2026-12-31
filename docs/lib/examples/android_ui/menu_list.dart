import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Grouped menu with nested commands.
@Preview(
  name: 'Grouped menu with nested commands',
  group: 'Material 2',
  size: .new(640, 326),
)
Widget m2MenuList() =>
    const AndroidStartExample(child: AndroidMenuListExample());

/// Grouped menu with nested commands.
class const AndroidMenuListExample({super.key}) extends HookWidget {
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
          AndroidMenu(
            autofocus: false,
            items: [
              const AndroidMenuItem.group(title: 'Document'),
              AndroidMenuItem(
                title: 'Save',
                onPressed: () => action.value = 'Saved',
              ),
              AndroidMenuItem(
                title: 'Export',
                children: [
                  for (final ext in ['PDF', 'PNG'])
                    AndroidMenuItem(
                      title: ext,
                      onPressed: () => action.value = 'Export: $ext',
                    ),
                ],
              ),
              const AndroidMenuItem.divider(),
              const AndroidMenuItem(title: 'Delete', disabled: true),
            ],
          ),
          // #endregion usage
          Text(action.value),
        ],
      ),
    );
  }
}
