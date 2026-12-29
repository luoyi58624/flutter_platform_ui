import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Quick actions and a teaching tip.
@Preview(
  name: 'Quick actions and a teaching tip',
  group: 'Windows',
  size: .new(640, 392),
)
Widget winFlyout() => const WinStartExample(child: WinFlyoutExample());

/// Quick actions and a teaching tip.
class const WinFlyoutExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final sync = useState(false);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        // #region usage
        WinFlyout(
          width: 196,
          showTail: true,
          trigger: (_, f) =>
              WinButton(onTap: (_) => f.toggle(), child: 'Sync options'),
          builder: (_, f) => Column(
            mainAxisSize: .min,
            spacing: 10,
            children: [
              Text(sync.value ? 'Sync is on' : 'Sync is off'),
              WinButton(
                primary: true,
                onTap: (_) {
                  sync.value = !sync.value;
                  f.close();
                },
                child: sync.value ? 'Pause' : 'Enable',
              ),
            ],
          ),
        ),
        // #endregion usage
        // #region tip
        WinTeachingTip(
          title: 'Cloud backup',
          message: 'Sync a copy after each edit.',
          closeLabel: 'Close',
          trigger: (_, f) =>
              WinHyperlink('How does it work?', onPressed: f.toggle),
        ),
        // #endregion tip
        Text(sync.value ? 'Connected' : 'Offline'),
      ],
    );
  }
}
