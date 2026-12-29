import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Vertical sliders with independent levels.
class const BaseLevelsExample({super.key}) extends StatefulWidget {
  @override
  State<BaseLevelsExample> createState() => _BaseLevelsExampleState();
}

class _BaseLevelsExampleState extends State<BaseLevelsExample> {
  final channels = [45.0, 80.0, 60.0];

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      for (final (i, name) in ['Low', 'Mid', 'High'].indexed)
        Column(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            Div(child: '${channels[i].round()}'),
            SizedBox(
              height: 140,
              child: Slider<double>(
                orientation: .vertical,
                value: channels[i],
                step: 5,
                onChanged: (v) => setState(() => channels[i] = v),
                builder: (_, _) => .new(
                  trackHeight: 18,
                  rail: const Div(style: .new(bgColor: .new(0xffece7fb))),
                  fill: const Div(style: .new(bgColor: .new(0xff7864d9))),
                  thumbBuilder: (_, _) => const Div(
                    style: .new(height: 8, bgColor: .new(0xff302c63)),
                  ),
                ),
              ),
            ),
            Div(child: name),
          ],
        ),
    ],
  );
}
