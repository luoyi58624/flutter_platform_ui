import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Return a typed selection without treating cancellation as an action.
@Preview(name: 'Action sheet', group: 'iOS', size: .new(640, 376))
Widget iosActionSheet() =>
    const IosStartExample(version: .ios26, child: _ListActions());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosActionSheet()));
}

enum _Action { pin, remove }

class _ListActions extends HookWidget {
  const _ListActions();

  @override
  Widget build(BuildContext context) {
    final pinned = useState(false);
    final removed = useState(false);

    // #region usage
    Future<void> showActions() async {
      final action = await CupertinoActionSheet.show<_Action>(
        context,
        title: 'Weekend in Kyoto',
        message: 'Choose a list action.',
        actions: [
          .new(
            value: .pin,
            child: pinned.value ? 'Unpin list' : 'Pin list',
            isDefaultAction: true,
          ),
          const .new(
            value: .remove,
            child: 'Remove list',
            isDestructiveAction: true,
          ),
        ],
        cancelLabel: 'Cancel',
      );
      if (!context.mounted || action == null) return;
      switch (action) {
        case .pin:
          pinned.value = !pinned.value;
        case .remove:
          removed.value = true;
      }
    }
    // #endregion usage

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        const Div(
          style: .new(fontSize: 20, fontWeight: .w600),
          child: 'Weekend in Kyoto',
        ),
        Div(
          child: removed.value
              ? 'In Trash'
              : pinned.value
              ? 'Pinned'
              : 'Saved',
        ),
        if (removed.value)
          Button(
            variant: .flat,
            onTap: (_) => removed.value = false,
            child: 'Restore',
          )
        else
          Button(onTap: (_) => showActions(), child: 'List actions'),
      ],
    );
  }
}
