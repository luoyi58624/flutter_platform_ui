import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Drawer and confirmation.
@Preview(
  name: 'Drawer and confirmation',
  group: 'Material 2',
  size: .new(640, 418),
)
Widget m2Overlays() =>
    const AndroidStartExample(child: AndroidOverlaysExample());

/// Confirm a selection from the drawer.
class AndroidOverlaysExample extends HookWidget {
  const AndroidOverlaysExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final folder = useState('Inbox');

    Future<void> move() async {
      final target = await AndroidDrawer.show<String>(
        context,
        child: FolderList(selected: folder.value),
      );
      if (!context.mounted || target == null || target == folder.value) return;
      final confirmed = await AndroidDialogConfirm.show(
        context,
        title: 'Move mail',
        child: 'Move to $target?',
        confirmText: 'Move',
        cancelText: 'Cancel',
      );
      if (context.mounted && confirmed) folder.value = target;
    }

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Text('Folder: ${folder.value}'),
        AndroidButton(
          type: .primary,
          child: 'Move to...',
          onTap: (_) => move(),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Return the destination from inside the drawer route.
class const FolderList({super.key, required final String selected})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final name in ['Inbox', 'Work', 'Home'])
        AndroidListTile(
          title: name,
          selected: name == selected,
          onTap: (_) => Navigator.pop(context, name),
        ),
    ],
  );
}
// #endregion implementation
