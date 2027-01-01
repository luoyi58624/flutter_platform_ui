import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useRef, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Document tabs.
@Preview(name: 'Document tabs', group: 'Windows', size: .new(640, 372))
Widget winDocuments() => const WinStartExample(child: WinDocumentsExample());

/// Keep independent editors in document tabs.
class WinDocumentsExample extends HookWidget {
  const WinDocumentsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region implementation
    final ids = useState(const [1, 2]);
    final next = useRef(3);
    final current = useState(1);
    final wrap = useState(true);

    void add() {
      current.value = next.value++;
      ids.value = [...ids.value, current.value];
    }

    void close(int id) {
      ids.value = [...ids.value]..remove(id);
      if (current.value == id) current.value = ids.value.first;
    }
    // #endregion implementation

    return Column(
      children: [
        Switch(
          label: 'Wrap',
          value: wrap.value,
          onChanged: (v) => wrap.value = v,
        ),
        // #region usage
        Expanded(
          child: WinDocumentTabs<int>(
            value: current.value,
            onChanged: (id) => current.value = id!,
            onAdd: add,
            onClose: ids.value.length > 1 ? close : null,
            tabs: [
              for (final id in ids.value)
                .new(
                  value: id,
                  label: 'Note $id',
                  child: WinTextEditor(
                    key: ValueKey(id),
                    style: .new(softWrap: wrap.value),
                    placeholder: 'Start typing...',
                  ),
                ),
            ],
          ),
        ),
        // #endregion usage
        // #region status
        WinStatusBar(
          message: Text('Notes: ${ids.value.length}'),
          parts: [.new(66, Text('No. ${current.value}'))],
        ),
        // #endregion status
      ],
    );
  }
}
