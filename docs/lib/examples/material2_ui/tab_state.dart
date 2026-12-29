import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Preserve or recreate the inactive tab.
@Preview(
  name: 'Preserve or recreate the inactive tab',
  group: 'Material 2',
  size: .new(640, 362),
)
Widget m2TabState() => const M2StartExample(child: M2TabStateExample());

/// Preserve or recreate the inactive tab.
class const M2TabStateExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final keep = useState(true);

    return Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        // #region toggle
        M2Switch.tile(
          title: 'Keep draft',
          value: keep.value,
          onChanged: (v) => keep.value = v,
        ),
        // #endregion toggle
        // #region usage
        SizedBox(
          height: 176,
          child: M2Tabs<int>(
            keepAlive: keep.value,
            value: 0,
            tabs: const [
              .new(
                value: 0,
                label: 'Write',
                child: Padding(
                  padding: .all(10),
                  child: M2Input(placeholder: 'Type here'),
                ),
              ),
              .new(
                value: 1,
                label: 'Read',
                child: Center(child: Text('Switch back to Write')),
              ),
            ],
          ),
        ),
        // #endregion usage
      ],
    );
  }
}
