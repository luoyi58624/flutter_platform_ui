import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Edit an address and record a shortcut.
@Preview(
  name: 'Edit an address and record a shortcut',
  group: 'Windows',
  size: .new(640, 310),
)
Widget winKeys() => const WinStartExample(child: WinKeysExample());

/// Edit an address and record a shortcut.
class const WinKeysExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final ip = useState('192.0.2.8');
    final shortcut = useState<Shortcut?>(null);

    return SizedBox(
      width: 270,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          // #region usage
          WinIpAddressBox(
            value: ip.value,
            semanticLabel: 'IPv4',
            onChanged: (v) => ip.value = v,
          ),
          // #endregion usage
          Text('Address: ${ip.value}'),
          // #region keys
          WinHotKeyBox(
            value: shortcut.value,
            semanticLabel: 'Shortcut',
            placeholder: 'Press a shortcut',
            onChanged: (v) => shortcut.value = v,
          ),
          // #endregion keys
          // #region keypad
          Wrap(
            spacing: 8,
            children: [
              for (final key in ['1', '2', '3'])
                WinKeycap(
                  onPressed: () => ip.value = '192.0.2.$key',
                  child: key,
                ),
            ],
          ),
          // #endregion keypad
        ],
      ),
    );
  }
}
