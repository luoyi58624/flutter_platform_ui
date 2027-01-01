import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useListenable, useMemoized;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Notes on the taskbar.
@Preview(name: 'Notes on the taskbar', group: 'Windows', size: .new(640, 436))
Widget winWindow() => const WinStartExample(child: WinWindowExample());

/// Restore a note from the taskbar.
class WinWindowExample extends HookWidget {
  const WinWindowExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final manager = useMemoized(WinWindowManager.new);
    useEffect(() => manager.dispose, [manager]);

    void open() {
      manager.open(
        id: 'note',
        title: 'Notes',
        size: const .new(330, 200),
        minimumSize: const .new(200, 120),
        child: const WinTextEditor(
          style: .new(softWrap: true),
          placeholder: 'Type here...',
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: WinWindowHost(
            manager: manager,
            background: const Div(style: .new(bgColor: .new(0xffdeebf8))),
          ),
        ),
        NoteTaskbar(manager: manager, onNew: open),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Listen to the manager only where the task list is rendered.
class const NoteTaskbar({
  super.key,
  required final WinWindowManager manager,
  required final VoidCallback onNew,
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    useListenable(manager);
    return WinTaskbar(
      leading: WinTaskButton(
        label: 'New note',
        onPressed: onNew,
        child: const WinIcon(.add),
      ),
      tasks: [
        for (final window in manager.windows)
          WinTaskButton(
            label: window.title,
            active: window.active,
            running: true,
            onPressed: window.active ? window.minimize : window.activate,
            child: const WinStockIcon(.text),
          ),
      ],
    );
  }
}
// #endregion implementation
