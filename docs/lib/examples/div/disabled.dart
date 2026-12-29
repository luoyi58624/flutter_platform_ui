import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

/// Keep the count when disabling the action.
class DisabledExample extends StatefulWidget {
  const DisabledExample({super.key});

  @override
  State<DisabledExample> createState() => _DisabledExampleState();
}

class _DisabledExampleState extends State<DisabledExample> {
  int count = 0;

  @override
  Widget build(BuildContext context) => Picker(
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
        onTap: (_) => setState(() => count++),
        cursor: SystemMouseCursors.click,
      ),
      child: 'Add to bag  ·  $count',
    ),
  );
}
