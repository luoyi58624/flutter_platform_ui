import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

void main() => runApp(const WinAppearanceExample());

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
          WinButton(
            primary: true,
            child: 'Switch look',
            onTap: (_) => aero.value = !aero.value,
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
