import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Usage history.
@Preview(name: 'Usage history', group: 'Windows', size: .new(640, 354))
Widget winProgress() => const WinStartExample(child: WinProgressExample());

/// Plot a series of progress values.
class WinProgressExample extends HookWidget {
  const WinProgressExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region implementation
    final samples = useState(const <double>[10, 40, 20, 35, 60]);

    final percent = samples.value.last;

    void update(double v) {
      samples.value = [
        ...samples.value.skip(samples.value.length == 40 ? 1 : 0),
        v,
      ];
    }
    // #endregion implementation

    // #region usage
    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        SizedBox(
          height: 94,
          child: WinHistoryChart(
            samples: samples.value,
            semanticLabel: 'Recent usage',
          ),
        ),
        Row(
          children: [
            Progress.circle(max: 1, value: percent / 100),
            const SizedBox(width: 12),
            Expanded(child: Progress(max: 1, value: percent / 100)),
          ],
        ),
        Slider<double>(value: percent, step: 1, onChanged: update),
        Text('Usage ${percent.round()}%'),
      ],
    );
    // #endregion usage
  }
}
