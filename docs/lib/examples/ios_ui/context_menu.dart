import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div, Icon;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Use touch or a secondary mouse button to open commands.
@Preview(name: 'Long-press menu', group: 'iOS', size: .new(640, 370))
Widget iosContextMenu() =>
    const IosStartExample(version: .ios26, child: _Note());

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosContextMenu()));
}

class _Note extends HookWidget {
  const _Note();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final pinned = useState(false);
    final archived = useState(false);
    if (archived.value) {
      return Button(
        onTap: (_) => archived.value = false,
        child: 'Restore note',
      );
    }
    return ContextMenu(
      menus: [
        .new(
          title: pinned.value ? 'Unpin' : 'Pin note',
          trailing: _pin,
          onPressed: () => pinned.value = !pinned.value,
        ),
        const .new(title: 'Share', disabled: true),
        const .divider(),
        .new(
          title: 'Archive',
          style: .new(
            color: IosColors.systemRed.resolveFrom(context),
            iconColor: IosColors.systemRed.resolveFrom(context),
          ),
          onPressed: () => archived.value = true,
        ),
      ],
      child: Div(
        style: .new(
          width: 212,
          padding: .all(18),
          borderRadius: .circular(20),
          bgColor: Div.of(context).cardColor,
          iconColor: Div.of(context).primary,
          iconSize: 22,
        ),
        child: Column(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            if (pinned.value) _pin,
            const Div(
              style: .new(fontSize: 18, fontWeight: .w600),
              child: 'Travel notes',
            ),
            Div(
              style: const .new(fontSize: 13),
              child: pinned.value ? 'Pinned' : 'Hold or right-click',
            ),
          ],
        ),
      ),
    );
    // #endregion usage
  }

  static const _pin = Icon.svg(
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" '
    'stroke-linecap="round" stroke-linejoin="round">'
    '<path d="m14 3 7 7-3 1-4 5v4L4 10h4l5-4 1-3ZM9 15l-6 6"/></svg>',
  );
}
