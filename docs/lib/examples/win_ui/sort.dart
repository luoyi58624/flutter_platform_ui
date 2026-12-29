import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Reorder a list by dragging.
class const WinSortExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final names = useState(const ['Draft', 'Review', 'Export', 'Publish']);
    final selected = useState<Set<String>>(const {'Draft'});

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        SizedBox(
          height: 158,
          child: WinDragListBox<String>(
            options: [for (final name in names.value) .new(value: name)],
            selected: selected.value,
            onChanged: (v) => selected.value = v,
            onReorder: (name, index) {
              names.value = [...names.value]
                ..remove(name)
                ..insert(index, name);
            },
          ),
        ),
        Text('First: ${names.value.first}'),
      ],
    );
    // #endregion usage
  }
}
