import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Toggle the switch or its label.
@Preview(
  name: 'Toggle the switch or its label',
  group: 'Base widgets',
  size: .new(640, 132),
)
Widget baseSwitch() => const CoreExample(child: BaseSwitchExample());

/// Toggle the switch or its label.
class const BaseSwitchExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final enabled = useState(false);
    return Switch(
      modelValue: enabled,
      labelBuilder: (indicator) => Row(
        mainAxisSize: .min,
        spacing: 10,
        children: [
          indicator,
          SizedBox(width: 48, child: Div(child: enabled.value ? 'On' : 'Off')),
        ],
      ),
    );
    // #endregion usage
  }
}
