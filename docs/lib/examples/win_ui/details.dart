import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Details and sorting.
@Preview(name: 'Details and sorting', group: 'Windows', size: .new(640, 264))
Widget winDetails() => const WinStartExample(child: WinDetailsExample());

/// Sort and resize columns.
class WinDetailsExample extends HookWidget {
  const WinDetailsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final files = useMemoized(
      () => TableController(
        rowKey: 'id',
        headerCellBuilder: WinDetailsHeader.buildCell,
        columns: const [
          .new(
            prop: 'name',
            title: 'Name',
            flex: 1,
            minWidth: 96,
            initialSortAscending: true,
          ),
          .new(
            prop: 'size',
            title: 'KB',
            width: 94,
            initialSortAscending: true,
            align: .end,
          ),
        ],
        data: const [
          {'id': 1, 'name': 'Cover.png', 'size': 128},
          {'id': 2, 'name': 'Plan.txt', 'size': 8},
          {'id': 3, 'name': 'Trip.pdf', 'size': 96},
        ],
      ),
    );
    useEffect(() => files.dispose, [files]);

    return Table(controller: files);
    // #endregion usage
  }
}
