import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Primary, outline and disabled actions.
@Preview(
  name: 'Primary, outline and disabled actions',
  group: 'Base widgets',
  size: .new(640, 240),
)
Widget baseButtonStates() =>
    const CoreExample(child: BaseButtonStatesExample());

/// Primary, outline and disabled actions.
class const BaseButtonStatesExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final seats = useState(1);

    return SizedBox(
      width: 212,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            style: const .new(fontSize: 20, fontWeight: .w600),
            child: 'Seats: ${seats.value} / 4',
          ),
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              ActionButton(
                label: 'Remove',
                onPressed: seats.value == 0 ? null : () => seats.value--,
              ),
              ActionButton(
                label: 'Add',
                primary: true,
                onPressed: seats.value == 4 ? null : () => seats.value++,
              ),
            ],
          ),
          ActionButton(
            label: 'Reset to one',
            block: true,
            onPressed: seats.value == 1 ? null : () => seats.value = 1,
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// A filled or outlined action. A null callback disables the button.
class const ActionButton({
  super.key,
  required final String label,
  required final VoidCallback? onPressed,
  final bool primary = false,
  final bool block = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Button(
    disabled: onPressed == null,
    block: block,
    onTap: (_) => onPressed?.call(),
    style: .new(
      width: block ? null : 94,
      height: 40,
      borderRadius: .circular(9),
      border: const .all(borderColor: .new(0xff087565)),
      color: .new(primary ? 0xffffffff : 0xff087565),
      bgColor: .new(primary ? 0xff087565 : 0xffffffff),
      onHover: const .new(bgColor: .new(0xff184e45), color: .new(0xffffffff)),
      onFocusVisible: const .new(
        outline: .new(
          outlineWidth: 2,
          outlineOffset: 3,
          outlineColor: .new(0xff479bfa),
        ),
      ),
      onTap: const .new(opacity: .65),
      onDisabled: const .new(opacity: .4),
    ),
    child: label,
  );
}
// #endregion implementation
