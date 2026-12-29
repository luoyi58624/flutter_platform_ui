import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Range with steps, ticks and custom thumbs.
class const BaseRangeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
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
          Slider<List<double>>.range(
            value: range.value,
            step: 10,
            marks: true,
            disableSwap: true,
            commitOnEnd: true,
            onChanged: (v) => range.value = v,
            builder: (_, state) => .new(
              trackHeight: 8,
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
              thumbBuilder: (_, i) => Div(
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
        ],
      ),
    );
  }
}
