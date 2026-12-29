import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Plot a series of progress values.
class WinProgressExample extends StatefulWidget {
  const WinProgressExample({super.key});

  @override
  State<WinProgressExample> createState() => _WinProgressExampleState();
}

class _WinProgressExampleState extends State<WinProgressExample> {
  double percent = 60;
  final samples = <double>[10, 40, 20, 35, 60];

  void update(double v) {
    setState(() {
      percent = v;
      samples.add(v);
      if (samples.length > 40) samples.removeAt(0);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      SizedBox(
        height: 94,
        child: WinHistoryChart(
          samples: [...samples],
          semanticLabel: 'Recent usage',
        ),
      ),
      Row(
        children: [
          WinProgressRing(value: percent / 100),
          const SizedBox(width: 12),
          Expanded(child: WinProgressBar(value: percent / 100)),
        ],
      ),
      WinSlider(value: percent, step: 1, onChanged: update),
      Text('Usage ${percent.round()}%'),
    ],
  );
}
