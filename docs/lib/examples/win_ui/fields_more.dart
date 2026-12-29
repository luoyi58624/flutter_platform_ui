import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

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
