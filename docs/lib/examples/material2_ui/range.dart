import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Range selection and buffered playback.
class const M2RangeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final slice = useState<List<double>>(const [20, 65]);

    return SizedBox(
      width: 328,
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          Text(
            'Clip: ${slice.value.first.round()}s - ${slice.value.last.round()}s',
          ),
          // #region usage
          M2Slider<List<double>>.range(
            value: slice.value,
            step: 5,
            marks: true,
            disableSwap: true,
            valueLabelFormat: (v, _) => '${v.round()}s',
            onChanged: (v) => slice.value = v,
          ),
          // #endregion usage
          // #region progress
          M2Progress(
            value: slice.value.first,
            buffer: slice.value.last,
            color: const .new(0xff16886d),
          ),
          // #endregion progress
        ],
      ),
    );
  }
}
