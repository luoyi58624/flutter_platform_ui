import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Disclosure with a custom child.
class const BaseButtonExpandExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final open = useState(false);

    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: .min,
        children: [
          Button(
            block: true,
            expanded: open.value,
            semanticLabel: 'Trip details',
            event: .new(onTap: (_) => open.value = !open.value),
            style: .new(
              padding: const .all(12),
              bgColor: const .new(0xffedf1ff),
              color: const .new(0xff30407b),
              borderRadius: .circular(10),
              onSelected: const .new(
                bgColor: .new(0xff3c4794),
                color: .new(0xffffffff),
              ),
            ),
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                const Div(child: 'Trip details'),
                Div(child: open.value ? '-' : '+'),
              ],
            ),
          ),
          if (open.value)
            const Div(
              style: .new(padding: .all(14)),
              child: '09:30   Bath to Bristol',
            ),
        ],
      ),
    );
  }
}
