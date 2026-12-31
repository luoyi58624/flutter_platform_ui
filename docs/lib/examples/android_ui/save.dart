import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Loading, disabled and full-width buttons.
@Preview(
  name: 'Loading, disabled and full-width buttons',
  group: 'Material 2',
  size: .new(640, 236),
)
Widget m2Save() => const AndroidStartExample(child: AndroidSaveExample());

/// Loading, disabled and full-width buttons.
class const AndroidSaveExample({super.key}) extends HookWidget {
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
          AndroidButton(
            block: true,
            type: .primary,
            loading: busy.value,
            onTap: (_) => save(),
            child: 'Save draft',
          ),
          AndroidButton(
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
