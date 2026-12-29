import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Rename and properties.
@Preview(name: 'Rename and properties', group: 'Windows', size: .new(640, 472))
Widget winDialogs() => const WinStartExample(child: WinDialogsExample());

/// Rename a file and inspect its properties.
class WinDialogsExample extends HookWidget {
  const WinDialogsExample({super.key});

  @override
  Widget build(BuildContext context) {
    final name = useState('Trip');

    // #region rename
    Future<void> rename() async {
      final next = await WinDialog.prompt(
        context,
        title: 'Rename',
        accept: 'Rename',
        cancel: 'Cancel',
        message: 'New name',
        initialValue: name.value,
        maxLength: 14,
        validate: (v) => v.trim().isEmpty ? 'Name required' : null,
      );
      if (context.mounted && next != null) name.value = next.trim();
    }
    // #endregion rename

    // #region properties
    void properties() {
      WinDialog.show<bool>(
        context,
        builder: (_) => FileProperties(name: name.value),
      );
    }
    // #endregion properties

    // #region usage
    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Text(name.value),
        WinCommandLink(
          title: 'Rename',
          note: 'Name required',
          onPressed: rename,
        ),
        WinButton(child: 'Info', onTap: (_) => properties()),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Split the file properties into two tabs.
class const FileProperties({super.key, required final String name})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WinPropertySheet<int>(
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
  );
}
// #endregion implementation
