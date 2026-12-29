import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;
import 'package:material2_ui/material2_ui.dart';

/// Select files and sort by size.
class M2TableExample extends HookWidget {
  const M2TableExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final files = useMemoized(
      () => TableController(
        rowKey: 'id',
        columns: const [
          .new(type: .checkbox),
          .new(prop: 'name', title: 'File', minWidth: 80, flex: 1),
          .new(prop: 'size', title: 'KB', sort: true, width: 80, align: .end),
        ],
        data: const [
          {'id': 1, 'name': 'Poster', 'size': 240},
          {'id': 2, 'name': 'Ticket', 'size': 32},
          {'id': 3, 'name': 'Map', 'size': 128},
        ],
      ),
    );
    useEffect(() => files.dispose, [files]);

    return M2Table(controller: files, height: 260);
    // #endregion usage
  }
}
