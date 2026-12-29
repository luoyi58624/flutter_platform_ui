import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Control progress with a slider.
class M2ProgressExample extends StatefulWidget {
  const M2ProgressExample({super.key});

  @override
  State<M2ProgressExample> createState() => _M2ProgressExampleState();
}

class _M2ProgressExampleState extends State<M2ProgressExample> {
  double value = 35;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      M2Progress.circle(value: value),
      Text('Done: ${value.round()}%'),
      M2Progress(value: value),
      M2Slider<double>(
        value: value,
        min: 0,
        max: 100,
        step: 5,
        onChanged: (v) => setState(() => value = v),
      ),
    ],
  );
}
