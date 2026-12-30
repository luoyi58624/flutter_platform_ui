import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Read the current slider value.
@Preview(
  name: 'Read the current slider value',
  group: 'Base widgets',
  size: .new(640, 182),
)
Widget baseSlider() => const CoreExample(child: BaseSliderExample());

/// Read the current slider value.
class const BaseSliderExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final level = useState<double>(30);

    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(child: 'Level: ${level.value.round()}'),
          Slider<double>(modelValue: level),
        ],
      ),
    );
    // #endregion usage
  }
}
