import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Select an interval and preview a point.
@Preview(
  name: 'Select an interval and preview a point',
  group: 'Windows',
  size: .new(640, 274),
)
Widget winSliders() => const WinStartExample(child: WinSlidersExample());

/// Select an interval and preview a point.
class const WinSlidersExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final range = useState<List<double>>(const [20, 80]);
    final point = useState<double>(50);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        Slider<List<double>>.range(
          disableSwap: true,
          value: range.value,
          step: 5,
          commitOnEnd: true,
          onChanged: (v) => range.value = v,
        ),
        Slider<double>(
          value: point.value,
          step: 1,
          onChanged: (v) => point.value = v,
        ),
        Text(
          point.value >= range.value.first && point.value <= range.value.last
              ? 'In range'
              : 'Out of range',
        ),
      ],
    );
    // #endregion usage
  }
}
