import 'package:core_widgets/base_widgets.dart'
    show Slider, SliderThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Vertical sliders with independent levels.
@Preview(
  name: 'Vertical sliders with independent levels',
  group: 'Base widgets',
  size: .new(640, 286),
)
Widget baseLevels() => const CoreExample(child: BaseLevelsExample());

/// Vertical sliders with independent levels.
class const BaseLevelsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final channels = useState(const [45.0, 80.0, 60.0]);

    return Row(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        for (final (i, name) in ['Low', 'Mid', 'High'].indexed)
          ChannelFader(
            label: name,
            level: channels.value[i],
            onChanged: (level) =>
                channels.value = ([...channels.value]..[i] = level),
          ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// A vertical slider with a live readout and a channel label.
class const ChannelFader({
  super.key,
  required final String label,
  required final double level,
  required final ValueChanged<double> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      Div(child: '${level.round()}'),
      SizedBox(
        height: 140,
        child: Slider<double>(
          orientation: .vertical,
          value: level,
          step: 5,
          onChanged: onChanged,
          style: .new(
            vars: {
              Tokens.slider: SliderThemeData(
                trackHeight: 18,
                builder: (_, _) => .new(
                  rail: const Div(style: .new(bgColor: .new(0xffece7fb))),
                  fill: const Div(style: .new(bgColor: .new(0xff7864d9))),
                  thumbBuilder: (_, _) => const Div(
                    style: .new(height: 8, bgColor: .new(0xff302c63)),
                  ),
                ),
              ),
            },
          ),
        ),
      ),
      Div(child: label),
    ],
  );
}
// #endregion implementation
