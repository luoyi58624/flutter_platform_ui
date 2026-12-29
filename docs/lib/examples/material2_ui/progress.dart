import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Progress and slider.
@Preview(name: 'Progress and slider', group: 'Material 2', size: .new(640, 256))
Widget m2Progress() => const M2StartExample(child: M2ProgressExample());

/// Control progress with a slider.
class M2ProgressExample extends HookWidget {
  const M2ProgressExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final progress = useState<double>(35);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        M2Progress.circle(value: progress.value),
        Text('Done: ${progress.value.round()}%'),
        M2Progress(value: progress.value),
        M2Slider<double>(
          value: progress.value,
          min: 0,
          max: 100,
          step: 5,
          onChanged: (v) => progress.value = v,
        ),
      ],
    );
    // #endregion usage
  }
}
