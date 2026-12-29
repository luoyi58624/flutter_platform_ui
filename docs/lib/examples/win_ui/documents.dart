import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Keep independent editors in document tabs.
class WinDocumentsExample extends StatefulWidget {
  const WinDocumentsExample({super.key});

  @override
  State<WinDocumentsExample> createState() => _WinDocumentsExampleState();
}

class _WinDocumentsExampleState extends State<WinDocumentsExample> {
  final ids = [1, 2];
  int next = 3;
  int current = 1;
  bool wrap = true;

  void add() {
    setState(() {
      current = next++;
      ids.add(current);
    });
  }

  void close(int id) {
    setState(() {
      ids.remove(id);
      if (current == id) current = ids.first;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      WinSwitch(
        label: 'Wrap',
        value: wrap,
        onChanged: (v) => setState(() => wrap = v),
      ),
      Expanded(
        child: WinDocumentTabs<int>(
          value: current,
          onChanged: (id) => setState(() => current = id),
          onAdd: add,
          onClose: ids.length > 1 ? close : null,
          tabs: [
            for (final id in ids)
              .new(
                value: id,
                label: 'Note $id',
                child: WinTextEditor(
                  key: ValueKey(id),
                  wordWrap: wrap,
                  placeholder: 'Start typing...',
                ),
              ),
          ],
        ),
      ),
      WinStatusBar(
        message: Text('Notes: ${ids.length}'),
        parts: [.new(66, Text('No. $current'))],
      ),
    ],
  );
}
