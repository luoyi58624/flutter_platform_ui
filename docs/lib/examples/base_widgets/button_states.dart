import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Primary, outline and disabled actions.
class const BaseButtonStatesExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final seats = useState(1);

    Widget action(String name, int delta, bool disabled) => Button(
      disabled: disabled,
      onTap: (_) => seats.value += delta,
      style: .new(
        width: 94,
        height: 40,
        borderRadius: .circular(9),
        border: const .all(borderColor: .new(0xff087565)),
        color: .new(delta > 0 ? 0xffffffff : 0xff087565),
        bgColor: .new(delta > 0 ? 0xff087565 : 0xffffffff),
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
      child: name,
    );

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
              action('Remove', -1, seats.value == 0),
              action('Add', 1, seats.value == 4),
            ],
          ),
          Button(
            block: true,
            disabled: seats.value == 1,
            onTap: (_) => seats.value = 1,
            style: .new(
              padding: const .all(9),
              borderRadius: .circular(8),
              bgColor: const .new(0xffe3f4ef),
              color: const .new(0xff086457),
              onDisabled: const .new(opacity: .48),
            ),
            child: 'Reset to one',
          ),
        ],
      ),
    );
  }
}
