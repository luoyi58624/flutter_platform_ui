import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Password, multiline input and numeric steps.
@Preview(
  name: 'Password, multiline input and numeric steps',
  group: 'Windows',
  size: .new(640, 352),
)
Widget winFieldsMore() => const WinStartExample(child: WinFieldsMoreExample());

/// Password, multiline input and numeric steps.
class const WinFieldsMoreExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 284,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        // #region usage
        WinPasswordBox(value: 'sample', placeholder: 'Test only'),
        // #endregion usage
        // #region textarea
        WinInput.textarea(
          rows: 3,
          maxLength: 100,
          placeholder: 'Add notes...',
          clearable: true,
        ),
        // #endregion textarea
        // #region number
        WinNumberBox(
          min: 0,
          max: 10,
          stepStrictly: true,
          step: .5,
          precision: 1,
          value: 2,
          unit: ' kg',
          increaseLabel: 'More',
          decreaseLabel: 'Less',
        ),
        // #endregion number
      ],
    ),
  );
}
