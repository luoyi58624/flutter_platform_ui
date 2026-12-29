import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Numeric precision and live totals.
class const M2QuantityExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final kg = useState<num>(1.5);

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        M2InputNumber(
          value: kg.value,
          min: 0,
          max: 10,
          unit: ' kg',
          step: .5,
          precision: 1,
          stepStrictly: true,
          onChanged: (v) => kg.value = v ?? 0,
        ),
        Text('Total: USD ${(kg.value * 4.8).toStringAsFixed(2)}'),
      ],
    );
    // #endregion usage
  }
}
