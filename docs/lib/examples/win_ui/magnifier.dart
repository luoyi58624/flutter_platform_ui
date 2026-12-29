import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Inspect text with a magnifier.
class const WinMagnifierExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final active = useState(true);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        WinSwitch(
          label: 'Magnifier',
          value: active.value,
          onChanged: (v) => active.value = v,
        ),
        WinMagnifier(
          enabled: active.value,
          lensSize: const .new(148, 60),
          highlightPointer: true,
          child: const Padding(
            padding: .all(18),
            child: WinTextBlock(
              'ABCDEFG 0123456789',
              style: .new(fontSize: 11),
            ),
          ),
        ),
      ],
    );
    // #endregion usage
  }
}
