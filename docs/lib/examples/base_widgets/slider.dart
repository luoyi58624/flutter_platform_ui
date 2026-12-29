import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Read a slider without a skin.
class const BaseSliderExample({super.key}) extends StatefulWidget {
  @override
  State<BaseSliderExample> createState() => _BaseSliderExampleState();
}

class _BaseSliderExampleState extends State<BaseSliderExample> {
  double value = 30;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Div(child: 'Level: ${value.round()}'),
        Div(
          style: const .new(border: .all(borderColor: .new(0xff9eaebe))),
          child: Slider<double>(
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ],
    ),
  );
}
