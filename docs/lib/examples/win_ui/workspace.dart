import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Tabs and scroll frames.
@Preview(name: 'Tabs and scroll frames', group: 'Windows', size: .new(640, 362))
Widget winWorkspace() => const WinStartExample(child: WinWorkspaceExample());

/// Keep the current folder separate from the list's scroll position.
class const WinWorkspaceExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final folder = useState('Drafts');
    final month = useState(1);

    return SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          WinTabs<String>(
            value: folder.value,
            tabs: const [
              .new(value: 'Drafts', label: 'Drafts'),
              .new(value: 'Sent', label: 'Sent'),
            ],
            onChanged: (v) => folder.value = v,
          ),
          MonthStrip(
            value: month.value,
            onChanged: (value) => month.value = value,
          ),
          SizedBox(
            height: 168,
            child: MessageList(folder: folder.value, month: month.value),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Keep all twelve months reachable in a narrow window.
class const MonthStrip({
  super.key,
  required final int value,
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WinScrollStrip(
    label: 'Month',
    child: Row(
      mainAxisSize: .min,
      spacing: 6,
      children: [
        for (var m = 1; m <= 12; m++)
          WinToggleButton(
            value: value == m,
            onChanged: (_) => onChanged(m),
            child: 'M$m',
          ),
      ],
    ),
  );
}

/// Scroll a fixed row height at a time.
class const MessageList({
  super.key,
  required final String folder,
  required final int month,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WinScrollFrame(
    verticalStep: 28,
    fixedTracks: const {.vertical},
    child: Scroll(
      children: <Widget>[
        for (var i = 1; i <= 40; i++)
          Div(
            style: const .new(height: 28, alignment: .centerLeft),
            child: '$folder / $month / $i',
          ),
      ],
    ),
  );
}
// #endregion implementation
