import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Read a slider without a skin.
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
          Div(
            style: const .new(border: .all(borderColor: .new(0xff9eaebe))),
            child: Slider<double>(
              value: level.value,
              onChanged: (v) => level.value = v,
            ),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}
