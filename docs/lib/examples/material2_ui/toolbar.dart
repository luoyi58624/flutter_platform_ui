import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Floating toolbar.
@Preview(name: 'Floating toolbar', group: 'Material 2', size: .new(640, 298))
Widget m2Toolbar() => const M2StartExample(child: M2ToolbarExample());

/// Combine a floating toolbar with a custom panel.
class M2ToolbarExample extends HookWidget {
  const M2ToolbarExample({super.key});

  @override
  Widget build(BuildContext context) {
    final size = useState(16);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        M2FloatingToolbar(
          items: [
            .new(
              title: 'Smaller',
              disabled: size.value <= 12,
              onPressed: () => size.value -= 2,
            ),
            .new(
              title: 'Zoom',
              disabled: size.value >= 24,
              onPressed: () => size.value += 2,
            ),
          ],
        ),
        // #endregion usage
        // #region panel
        M2Dropdown(
          builder: (context) => M2Card(
            child: M2ListTile(
              title: 'Reset size',
              onTap: (_) {
                Popup.of(context).close();
                size.value = 16;
              },
            ),
          ),
          child: Text(
            'Body · ${size.value} px ▾',
            style: .new(fontSize: size.value.toDouble()),
          ),
        ),
        // #endregion panel
      ],
    );
  }
}
