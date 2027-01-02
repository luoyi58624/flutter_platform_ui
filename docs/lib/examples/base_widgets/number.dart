import 'package:core_widgets/base_widgets.dart'
    show Button, InputNumber, InputNumberState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useValueNotifier;

import '../cores/start.dart' show CoreExample;

/// Number stepper with a unit and bounds.
@Preview(
  name: 'Number stepper with a unit and bounds',
  group: 'Base widgets',
  size: .new(640, 160),
)
Widget baseNumber() => const CoreExample(child: BaseNumberExample());

/// Number stepper with a unit and bounds.
class const BaseNumberExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final amount = useMemoized(GlobalKey<InputNumberState>.new);

    return Row(
      mainAxisSize: .min,
      spacing: 10,
      children: [
        StepButton(
          label: '-',
          onPressed: () => amount.currentState?.stepBy(-1),
        ),
        SizedBox(
          width: 104,
          child: InputNumber(
            key: amount,
            modelValue: useValueNotifier<num?>(1.5),
            min: 0,
            max: 5,
            step: .5,
            stepStrictly: true,
            precision: 1,
            unit: ' kg',
            style: const .new(padding: .all(8), textAlign: .center),
          ),
        ),
        StepButton(label: '+', onPressed: () => amount.currentState?.stepBy(1)),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Share one touch target and pressed style between both steps.
class const StepButton({
  super.key,
  required final String label,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Button(
    style: .new(
      width: 36,
      height: 36,
      fontSize: 20,
      borderRadius: .circular(8),
      color: const .new(0xffffffff),
      bgColor: const .new(0xff087565),
      onTap: const .new(opacity: .65),
    ),
    onTap: (_) => onPressed(),
    child: label,
  );
}
// #endregion implementation
