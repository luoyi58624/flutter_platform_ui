import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Sort and select.
@Preview(name: 'Sort and select', group: 'Material 2', size: .new(640, 338))
Widget m2Table() => const AndroidStartExample(child: AndroidTableExample());

/// Select files and sort by size.
class AndroidTableExample extends HookWidget {
  const AndroidTableExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final files = useMemoized(
      () => TableController(
        rowKey: 'id',
        columns: const [
          .new(type: .checkbox),
          .new(prop: 'name', title: 'File', minWidth: 80, flex: 1),
          .new(
            prop: 'size',
            title: 'KB',
            initialSortAscending: true,
            width: 80,
            align: .end,
          ),
        ],
        data: const [
          {'id': 1, 'name': 'Poster', 'size': 240},
          {'id': 2, 'name': 'Ticket', 'size': 32},
          {'id': 3, 'name': 'Map', 'size': 128},
        ],
      ),
    );
    useEffect(() => files.dispose, [files]);

    return SizedBox(height: 260, child: Table(controller: files));
    // #endregion usage
  }
}
