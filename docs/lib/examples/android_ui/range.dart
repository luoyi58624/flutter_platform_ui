import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Range selection and buffered playback.
@Preview(
  name: 'Range selection and buffered playback',
  group: 'Material 2',
  size: .new(640, 262),
)
Widget m2Range() => const AndroidStartExample(child: AndroidRangeExample());

/// Range selection and buffered playback.
class const AndroidRangeExample({super.key}) extends HookWidget {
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
          AndroidSlider<List<double>>.range(
            value: slice.value,
            step: 5,
            marks: true,
            disableSwap: true,
            valueLabelFormat: (v, _) => '${v.round()}s',
            onChanged: (v) => slice.value = v,
          ),
          // #endregion usage
          // #region progress
          AndroidProgress(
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
