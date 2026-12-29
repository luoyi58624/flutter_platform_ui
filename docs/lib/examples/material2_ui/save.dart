import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Loading, disabled and full-width buttons.
@Preview(
  name: 'Loading, disabled and full-width buttons',
  group: 'Material 2',
  size: .new(640, 236),
)
Widget m2Save() => const M2StartExample(child: M2SaveExample());

/// Loading, disabled and full-width buttons.
class const M2SaveExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region implementation
    final busy = useState(false);
    final version = useState(0);

    Future<void> save() async {
      if (busy.value) return;
      busy.value = true;
      await Future<void>.delayed(const .new(milliseconds: 850));
      if (!context.mounted) return;

      busy.value = false;
      version.value++;
    }
    // #endregion implementation

    // #region usage
    return SizedBox(
      width: 260,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Text('Version ${version.value}'),
          M2Button(
            block: true,
            type: .primary,
            loading: busy.value,
            onTap: (_) => save(),
            child: 'Save draft',
          ),
          M2Button(
            block: true,
            variant: .outline,
            disabled: busy.value || version.value == 0,
            onTap: (_) => version.value = 0,
            child: 'Reset',
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
