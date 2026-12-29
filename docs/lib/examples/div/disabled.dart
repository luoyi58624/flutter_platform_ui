import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../picker.dart';

/// Disable an action.
@Preview(name: 'Disable an action', group: 'Div', size: .new(640, 184))
Widget divDisabled() => const DisabledExample();

/// Keep the count when disabling the action.
class DisabledExample extends HookWidget {
  const DisabledExample({super.key});

  @override
  Widget build(BuildContext context) {
    final count = useState(0);

    return Picker(
      const ['Enabled', 'Off'],
      (index) => Div(
        disabled: index == 1,
        style: .new(
          padding: const .symmetric(horizontal: 18, vertical: 12),
          borderRadius: .circular(12),
          bgColor: const .new(0xff087565),
          color: const .new(0xffffffff),
          onDisabled: const .new(
            bgColor: .new(0xffe1e5ea),
            color: .new(0xff637083),
          ),
        ),
        event: .new(
          onTap: (_) => count.value++,
          cursor: SystemMouseCursors.click,
        ),
        child: 'Add to bag  ·  ${count.value}',
      ),
    );
  }
}
