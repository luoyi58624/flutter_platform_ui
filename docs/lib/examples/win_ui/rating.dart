import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Half-star ratings and feedback states.
@Preview(
  name: 'Half-star ratings and feedback states',
  group: 'Windows',
  size: .new(640, 262),
)
Widget winRating() => const WinStartExample(child: WinRatingExample());

/// Half-star ratings and feedback states.
class const WinRatingExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final score = useState<double>(3.5);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinRatingControl(
          value: score.value,
          allowHalf: true,
          onChanged: (v) => score.value = v,
          semanticLabel: 'Rate',
        ),
        Text('${score.value} / 5'),
        WinInfoBar(
          score.value == 0
              ? 'Choose a score'
              : score.value < 3
              ? 'Needs work'
              : 'Thanks!',
          severity: score.value == 0
              ? .info
              : score.value < 3
              ? .warning
              : .success,
        ),
      ],
    );
    // #endregion usage
  }
}
