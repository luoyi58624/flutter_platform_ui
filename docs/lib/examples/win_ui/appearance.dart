import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Flat and Aero.
@Preview(name: 'Flat and Aero', group: 'Windows', size: .new(640, 258))
Widget winAppearance() => const WinAppearanceExample();

void main() {
  Components.instance = const WinComponents(labels: .english);
  runApp(const App(child: WinAppearanceExample()));
}

/// Switch between flat and Aero presets.
class WinAppearanceExample extends HookWidget {
  const WinAppearanceExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final aero = useState(false);

    return WinStartExample(
      components: .new(win7: aero.value, labels: .english),
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          WinSwitch(
            label: 'Aero',
            value: aero.value,
            onChanged: (v) => aero.value = v,
          ),
          const WinInput(placeholder: 'Type here first'),
          Button(
            type: .primary,
            child: 'Switch look',
            onTap: (_) => aero.value = !aero.value,
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
