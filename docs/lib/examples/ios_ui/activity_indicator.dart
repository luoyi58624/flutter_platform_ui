import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// Start and pause an indicator without shifting the button.
@Preview(name: 'Activity indicator', group: 'iOS', size: .new(640, 160))
Widget iosActivity() =>
    const IosStartExample(version: .ios26, child: _ActivityExample());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosActivity()));
}

class _ActivityExample extends HookWidget {
  const _ActivityExample();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final running = useState(false);
    return Wrap(
      alignment: .center,
      crossAxisAlignment: .center,
      spacing: 20,
      runSpacing: 8,
      children: [
        CupertinoActivityIndicator(
          animating: running.value,
          radius: 12,
          semanticLabel: running.value ? 'Loading' : 'Paused',
        ),
        Button(
          variant: .flat,
          onTap: (_) => running.value = !running.value,
          child: running.value ? 'Pause' : 'Start',
        ),
      ],
    );
    // #endregion usage
  }
}
