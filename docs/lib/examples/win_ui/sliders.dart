import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Select an interval and preview a point.
class const WinSlidersExample({super.key}) extends StatefulWidget {
  @override
  State<WinSlidersExample> createState() => _WinSlidersExampleState();
}

class _WinSlidersExampleState extends State<WinSlidersExample> {
  List<double> range = [20, 80];
  double value = 50;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      WinRangeSlider(
        values: range,
        step: 5,
        commitOnEnd: true,
        onChanged: (v) => setState(() => range = v),
      ),
      WinSlider(
        value: value,
        step: 1,
        onChanged: (v) => setState(() => value = v),
      ),
      Text(
        value >= range.first && value <= range.last
            ? 'In range'
            : 'Out of range',
      ),
    ],
  );
}
