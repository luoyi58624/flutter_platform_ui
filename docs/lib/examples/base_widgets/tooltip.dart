import 'package:core_widgets/base_widgets.dart' show PopupMenu, Tooltip;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Hover hints and click menus.
@Preview(
  name: 'Hover hints and click menus',
  group: 'Base widgets',
  size: .new(640, 268),
)
Widget baseTooltip() => const CoreExample(child: BaseTooltipExample());

/// Hover hints and click menus.
class const BaseTooltipExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final action = useState('Choose');

    return Wrap(
      spacing: 28,
      runSpacing: 14,
      children: [
        const Tooltip(
          message: 'Save a copy',
          child: Div(child: 'Help'),
        ),
        PopupMenu(
          menus: [
            for (final item in ['Copy', 'Move', 'Delete'])
              .new(
                title: item,
                disabled: item == 'Delete',
                onPressed: () => action.value = item,
              ),
          ],
          child: Div(child: '${action.value} +'),
        ),
      ],
    );
    // #endregion usage
  }
}
