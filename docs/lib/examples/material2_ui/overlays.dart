import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Confirm a selection from the drawer.
class M2OverlaysExample extends StatefulWidget {
  const M2OverlaysExample({super.key});

  @override
  State<M2OverlaysExample> createState() => _M2OverlaysExampleState();
}

class _M2OverlaysExampleState extends State<M2OverlaysExample> {
  String folder = 'Inbox';

  Future<void> move() async {
    final target = await M2Drawer.show<String>(
      context,
      child: Builder(
        builder: (context) => Column(
          children: [
            for (final name in ['Inbox', 'Work', 'Home'])
              M2ListTile(
                title: name,
                selected: name == folder,
                onTap: (_) => Navigator.pop(context, name),
              ),
          ],
        ),
      ),
    );
    if (!mounted || target == null || target == folder) return;
    final confirmed = await M2DialogConfirm.show(
      context,
      title: 'Move mail',
      child: 'Move to $target?',
      confirmText: 'Move',
      cancelText: 'Cancel',
    );
    if (mounted && confirmed) setState(() => folder = target);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Text('Folder: $folder'),
      M2Button(type: .primary, child: 'Move to...', onTap: (_) => move()),
    ],
  );
}
