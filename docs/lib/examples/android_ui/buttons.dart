import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Add to cart.
@Preview(name: 'Add to cart', group: 'Material 2', size: .new(640, 274))
Widget m2Buttons() => const AndroidStartExample(child: AndroidButtonsExample());

/// Choose a quantity and add it to the cart.
class AndroidButtonsExample extends HookWidget {
  const AndroidButtonsExample({super.key});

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
            AndroidButton(
              type: .primary,
              child: 'Add',
              onTap: (_) => total.value += copies.value,
            ),
            AndroidIconButton(
              icon: Icons.undo,
              tooltip: 'Minus one',
              disabled: total.value == 0,
              onTap: (_) => total.value--,
            ),
            AndroidButton(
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
  Widget build(BuildContext context) => AndroidButtonGroup<int>.single(
    value: value,
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
    items: [for (var n = 1; n <= 3; n++) .new(value: n, child: '$n')],
  );
}
// #endregion implementation
