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
        Input(
          obscureText: true,
          themeData: WinInputThemeData(allowReveal: true),
          value: 'sample',
          placeholder: 'Test only',
        ),
        // #endregion usage
        // #region textarea
        Input.textarea(
          minLine: 3,
          maxLine: 3,
          maxLength: 100,
          placeholder: 'Add notes...',
          themeData: WinInputThemeData(clearable: true),
        ),
        // #endregion textarea
        // #region number
        InputNumber(
          min: 0,
          max: 10,
          stepStrictly: true,
          step: .5,
          precision: 1,
          value: 2,
          unit: ' kg',
          themeData: WinInputThemeData(
            increaseLabel: 'More',
            decreaseLabel: 'Less',
          ),
        ),
        // #endregion number
      ],
    ),
  );
}
