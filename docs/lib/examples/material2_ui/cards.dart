import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Outlined, raised and selectable cards.
@Preview(
  name: 'Outlined, raised and selectable cards',
  group: 'Material 2',
  size: .new(640, 306),
)
Widget m2Cards() => const M2StartExample(child: M2CardsExample());

/// Outlined, raised and selectable cards.
class const M2CardsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final plan = useState('Basic');

    return SizedBox(
      width: 282,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          for (final name in ['Basic', 'Studio'])
            PlanCard(
              name: name,
              selected: plan.value == name,
              onPressed: () => plan.value = name,
            ),
          M2Button(
            type: .primary,
            child: 'Use ${plan.value}',
            onTap: (_) => M2Toast.show(context, '${plan.value} selected'),
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Apply the selected state to both the card surface and its caption.
class const PlanCard({
  super.key,
  required final String name,
  required final bool selected,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Card(
    variant: selected ? .base : .outline,
    selected: selected,
    onTap: (_) => onPressed(),
    style: const .new(padding: .all(16)),
    child: Row(
      mainAxisAlignment: .spaceBetween,
      children: [
        Text(name),
        Text(
          selected ? 'Selected' : 'Choose',
          style: .new(fontWeight: selected ? .w700 : .w400),
        ),
      ],
    ),
  );
}
// #endregion implementation
