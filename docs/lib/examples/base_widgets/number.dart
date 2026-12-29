import 'package:core_widgets/base_widgets.dart'
    show Button, InputNumber, InputNumberState;
import 'package:core_widgets/flutter_widgets.dart';

/// Number stepper with a unit and bounds.
class const BaseNumberExample({super.key}) extends StatefulWidget {
  @override
  State<BaseNumberExample> createState() => _BaseNumberExampleState();
}

class _BaseNumberExampleState extends State<BaseNumberExample> {
  final amount = GlobalKey<InputNumberState>();
  Widget step(String label, VoidCallback change) => Button(
    style: .new(
      width: 36,
      height: 36,
      fontSize: 20,
      borderRadius: .circular(8),
      color: const .new(0xffffffff),
      bgColor: const .new(0xff087565),
      onTap: const .new(opacity: .65),
    ),
    onTap: (_) => change(),
    child: label,
  );

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: 10,
    children: [
      step('-', () => amount.currentState!.decrease()),
      SizedBox(
        width: 104,
        child: InputNumber(
          key: amount,
          value: 1.5,
          min: 0,
          max: 5,
          step: .5,
          stepStrictly: true,
          precision: 1,
          unit: ' kg',
          style: const .new(padding: .all(8), textAlign: .center),
        ),
      ),
      step('+', () => amount.currentState!.increase()),
    ],
  );
}
