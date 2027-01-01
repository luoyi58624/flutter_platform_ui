import 'package:core_widgets/base_widgets.dart'
    show Slider, SliderThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Range with steps, ticks and custom thumbs.
@Preview(
  name: 'Range with steps, ticks and custom thumbs',
  group: 'Base widgets',
  size: .new(640, 196),
)
Widget baseRange() => const CoreExample(child: BaseRangeExample());

/// Range with steps, ticks and custom thumbs.
class const BaseRangeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final range = useState<List<double>>(const [20, 70]);

    return SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            child:
                '${range.value.first.round()} - ${range.value.last.round()} min',
          ),
          IntervalSlider(
            value: range.value,
            step: 10,
            onChanged: (v) => range.value = v,
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Draw the rail, fill, ticks and both thumbs for a stepped interval.
class const IntervalSlider({
  super.key,
  required final List<double> value,
  required final double step,
  required final ValueChanged<List<double>> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Slider<List<double>>.range(
    value: value,
    step: step,
    marks: true,
    disableSwap: true,
    commitOnEnd: true,
    onChanged: onChanged,
    style: .new(
      vars: {
        Tokens.slider: SliderThemeData(
          trackHeight: 8,
          builder: (_, _) => .new(
            thumbSize: 22,
            rail: const Div(style: .new(bgColor: .new(0xffdee7f3))),
            fill: const Div(style: .new(bgColor: .new(0xff1e9585))),
            markBuilder: (_, _, active) => Div(
              style: .new(
                width: 3,
                height: 3,
                bgColor: .new(active ? 0xffffffff : 0xff7a8799),
              ),
            ),
            thumbBuilder: (_, _) => Div(
              style: .new(
                bgColor: const .new(0xffffffff),
                borderRadius: .circular(11),
                border: const .all(
                  borderWidth: 3,
                  borderColor: .new(0xff087565),
                ),
              ),
            ),
          ),
        ),
      },
    ),
  );
}
// #endregion implementation
