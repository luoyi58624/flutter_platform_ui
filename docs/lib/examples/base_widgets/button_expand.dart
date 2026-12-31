import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Disclosure with a custom child.
@Preview(
  name: 'Disclosure with a custom child',
  group: 'Base widgets',
  size: .new(640, 232),
)
Widget baseButtonExpand() =>
    const CoreExample(child: BaseButtonExpandExample());

/// Disclosure with a custom child.
class const BaseButtonExpandExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final open = useState(false);

    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: .min,
        children: [
          DisclosureButton(
            label: 'Trip details',
            expanded: open.value,
            onPressed: () => open.value = !open.value,
          ),
          if (open.value)
            const Div(
              style: .new(padding: .all(14)),
              child: '09:30   Bath to Bristol',
            ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Use the same expanded state for the arrow, style and semantics.
class const DisclosureButton({
  super.key,
  required final String label,
  required final bool expanded,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Button(
    block: true,
    onTap: (_) => onPressed(),
    style: .new(
      padding: const .all(12),
      bgColor: expanded ? const .new(0xff3c4794) : const .new(0xffedf1ff),
      color: expanded ? const .new(0xffffffff) : const .new(0xff30407b),
      borderRadius: .circular(10),
    ),
    child: Row(
      mainAxisAlignment: .spaceBetween,
      children: [
        Div(
          semantics: .new(expanded: expanded),
          child: label,
        ),
        ExcludeSemantics(child: Div(child: expanded ? '-' : '+')),
      ],
    ),
  );
}
// #endregion implementation
