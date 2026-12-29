import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Choose a quantity and add it to the cart.
class M2ButtonsExample extends HookWidget {
  const M2ButtonsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final copies = useState(1);
    final total = useState(0);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        CopyCount(
          value: copies.value,
          onChanged: (value) => copies.value = value,
        ),
        Wrap(
          crossAxisAlignment: .center,
          spacing: 8,
          children: [
            M2Button(
              type: .primary,
              child: 'Add',
              onTap: (_) => total.value += copies.value,
            ),
            M2IconButton(
              icon: Icons.undo,
              tooltip: 'Minus one',
              disabled: total.value == 0,
              onTap: (_) => total.value--,
            ),
            M2Button(
              variant: .text,
              disabled: total.value == 0,
              child: 'Clear',
              onTap: (_) => total.value = 0,
            ),
          ],
        ),
        Text('Total: ${total.value}'),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Keep one quantity selected when adding to the cart.
class const CopyCount({
  super.key,
  required final int value,
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2ButtonGroup<int>.single(
    value: value,
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
    items: [for (var n = 1; n <= 3; n++) .new(value: n, child: '$n')],
  );
}
// #endregion implementation
