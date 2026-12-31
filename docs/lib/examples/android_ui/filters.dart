import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Style a live text sample with a multi-select group.
@Preview(
  name: 'Style a live text sample with a multi-select group',
  group: 'Material 2',
  size: .new(640, 232),
)
Widget m2Filters() => const AndroidStartExample(child: AndroidFiltersExample());

/// Style a live text sample with a multi-select group.
class const AndroidFiltersExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final flags = useState<List<String>>(const ['Bold']);

    return Column(
      mainAxisSize: .min,
      spacing: 20,
      children: [
        AndroidButtonGroup<String>.multi(
          values: flags.value,
          onValuesChanged: (v) => flags.value = v,
          items: const [
            .new(value: 'Bold', child: 'B'),
            .new(value: 'Blue', child: 'A'),
            .new(value: 'Large', child: 'A+'),
          ],
        ),
        Text(
          'Design notes',
          style: .new(
            fontSize: flags.value.contains('Large') ? 24 : 17,
            fontWeight: flags.value.contains('Bold') ? .w700 : .w400,
            color: flags.value.contains('Blue') ? const .new(0xff3481ea) : null,
          ),
        ),
      ],
    );
    // #endregion usage
  }
}
