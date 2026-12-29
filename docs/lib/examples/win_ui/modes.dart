import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Selector bar and a responsive radio grid.
@Preview(
  name: 'Selector bar and a responsive radio grid',
  group: 'Windows',
  size: .new(640, 302),
)
Widget winModes() => const WinStartExample(child: WinModesExample());

/// Selector bar and a responsive radio grid.
class const WinModesExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final view = useState<String?>('Grid');
    final order = useState<String?>('Name');

    return Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        // #region usage
        WinSelectorBar<String>(
          value: view.value,
          options: const [
            .new(value: 'Grid'),
            .new(value: 'List'),
          ],
          onChanged: (v) => view.value = v,
        ),
        // #endregion usage
        // #region radio
        WinRadioButtons<String>(
          value: order.value,
          maxColumns: 3,
          minColumnWidth: 90,
          options: const [
            .new(value: 'Name'),
            .new(value: 'Size'),
            .new(value: 'Type', disabled: true),
          ],
          onChanged: (v) => order.value = v,
        ),
        // #endregion radio
        Text('${view.value} / ${order.value}'),
      ],
    );
  }
}
