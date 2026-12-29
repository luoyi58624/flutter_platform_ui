import 'package:core_widgets/cores.dart' show BoxSelectable, BoxSelection, Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Selection follows stable IDs, not positions in the wrap.
class const BoxExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final count = useState(0);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        BoxSelection(
          onSelectionChanged: (change) => count.value = change.selectedCount,
          child: Padding(
            padding: const .all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in ['A', 'B', 'C', 'D', 'E', 'F'])
                  BoxSelectable(
                    value: id,
                    style: .new(
                      width: 54,
                      height: 42,
                      alignment: .center,
                      borderRadius: .circular(8),
                      color: const .new(0xff28534c),
                      bgColor: const .new(0xffeaf1ef),
                    ),
                    selectedStyle: const .new(
                      color: .new(0xffffffff),
                      bgColor: .new(0xff087565),
                    ),
                    child: Div(child: id),
                  ),
              ],
            ),
          ),
        ),
        Div(child: 'Selected: ${count.value}'),
      ],
    );
  }
}
