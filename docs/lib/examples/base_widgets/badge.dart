import 'package:core_widgets/base_widgets.dart' show Badge, Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Numeric, text and dot badges.
@Preview(
  name: 'Numeric, text and dot badges',
  group: 'Base widgets',
  size: .new(640, 198),
)
Widget baseBadge() => const CoreExample(child: BaseBadgeExample());

/// Numeric, text and dot badges.
class const BaseBadgeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final count = useState(9);

    return Column(
      mainAxisSize: .min,
      spacing: 26,
      children: [
        Wrap(
          spacing: 22,
          crossAxisAlignment: .center,
          children: [
            // #region usage
            Badge(
              bgColor: const .new(0xffb83556),
              value: count.value,
              max: 9,
              showZero: false,
              child: const Div(child: 'Inbox'),
            ),
            Badge(
              bgColor: const .new(0xff087565),
              isDot: true,
              hidden: count.value == 0,
              child: const Div(child: 'Feed'),
            ),
            const Badge(bgColor: .new(0xff5742bb), value: 'Beta'),
            // #endregion usage
          ],
        ),
        // #region actions
        Wrap(
          spacing: 22,
          children: [
            Button(onTap: (_) => count.value++, child: 'Add'),
            Button(onTap: (_) => count.value = 0, child: 'Read all'),
          ],
        ),
        // #endregion actions
      ],
    );
  }
}
