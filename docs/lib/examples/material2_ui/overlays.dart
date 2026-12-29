import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Confirm a selection from the drawer.
class M2OverlaysExample extends HookWidget {
  const M2OverlaysExample({super.key});

  @override
  Widget build(BuildContext context) {
    final folder = useState('Inbox');

    Future<void> move() async {
      final target = await M2Drawer.show<String>(
        context,
        child: Builder(
          builder: (context) => Column(
            children: [
              for (final name in ['Inbox', 'Work', 'Home'])
                M2ListTile(
                  title: name,
                  selected: name == folder.value,
                  onTap: (_) => Navigator.pop(context, name),
                ),
            ],
          ),
        ),
      );
      if (!context.mounted || target == null || target == folder.value) return;
      final confirmed = await M2DialogConfirm.show(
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
        M2Button(type: .primary, child: 'Move to...', onTap: (_) => move()),
      ],
    );
  }
}
