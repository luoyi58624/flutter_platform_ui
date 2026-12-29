import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Rename a file and inspect its properties.
class WinDialogsExample extends StatefulWidget {
  const WinDialogsExample({super.key});

  @override
  State<WinDialogsExample> createState() => _WinDialogsExampleState();
}

class _WinDialogsExampleState extends State<WinDialogsExample> {
  String name = 'Trip';

  Future<void> rename() async {
    final next = await WinDialog.prompt(
      context,
      title: 'Rename',
      accept: 'Rename',
      cancel: 'Cancel',
      message: 'New name',
      initialValue: name,
      maxLength: 14,
      validate: (v) => v.trim().isEmpty ? 'Name required' : null,
    );
    if (mounted && next != null) setState(() => name = next.trim());
  }

  void properties() {
    WinDialog.show<bool>(
      context,
      builder: (_) => WinPropertySheet<int>(
        title: 'Properties',
        height: 168,
        tabs: [
          .new(value: 1, label: 'General', child: WinPropertyRow('Name', name)),
          const .new(
            value: 2,
            label: 'Details',
            child: WinPropertyRow('Type', 'Text'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Text(name),
      WinCommandLink(title: 'Rename', note: 'Name required', onPressed: rename),
      WinButton(child: 'Info', onTap: (_) => properties()),
    ],
  );
}
