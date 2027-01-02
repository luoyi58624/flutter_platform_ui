import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useValueNotifier;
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
class const WinFieldsMoreExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 284,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        // #region usage
        Input(
          obscureText: true,
          themeData: const WinInputThemeData(allowReveal: true),
          modelValue: useValueNotifier('sample'),
          placeholder: 'Test only',
        ),
        // #endregion usage
        // #region textarea
        const Input.textarea(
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
          modelValue: useValueNotifier<num?>(2),
          unit: ' kg',
          themeData: const WinInputThemeData(
            increaseLabel: 'More',
            decreaseLabel: 'Less',
          ),
        ),
        // #endregion number
      ],
    ),
  );
}
