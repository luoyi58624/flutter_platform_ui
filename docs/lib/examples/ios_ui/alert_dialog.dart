import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Confirm a local change and allow an undo.
@Preview(name: 'Confirm removal', group: 'iOS', size: .new(640, 350))
Widget iosAlertDialog() =>
    const IosStartExample(version: .ios26, child: _ConfirmRemoval());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosAlertDialog()));
}

class _ConfirmRemoval extends HookWidget {
  const _ConfirmRemoval();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final removed = useState(false);
    Future<void> remove() async {
      final confirmed = await CupertinoAlertDialog.show(
        context,
        title: 'Remove ticket?',
        content: 'You can restore this ticket later.',
        confirmText: 'Remove',
        cancelText: 'Cancel',
        isDestructiveAction: true,
      );
      if (context.mounted && confirmed) removed.value = true;
    }

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        Div(
          style: const .new(fontWeight: .w600, fontSize: 18),
          child: removed.value ? 'Ticket removed' : 'Kyoto to Osaka',
        ),
        if (removed.value)
          Button(
            variant: .flat,
            onTap: (_) => removed.value = false,
            child: 'Restore',
          )
        else
          Button(onTap: (_) => remove(), child: 'Remove ticket'),
      ],
    );
    // #endregion usage
  }
}
