import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Numeric precision and live totals.
class const M2QuantityExample({super.key}) extends StatefulWidget {
  @override
  State<M2QuantityExample> createState() => _M2QuantityExampleState();
}

class _M2QuantityExampleState extends State<M2QuantityExample> {
  num kg = 1.5;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      M2InputNumber(
        value: kg,
        min: 0,
        max: 10,
        unit: ' kg',
        step: .5,
        precision: 1,
        stepStrictly: true,
        onChanged: (v) => setState(() => kg = v ?? 0),
      ),
      Text('Total: USD ${(kg * 4.8).toStringAsFixed(2)}'),
    ],
  );
}
