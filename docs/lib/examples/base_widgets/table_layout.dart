import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useListenable, useState;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Resize, cache and reopen a table.
@Preview(
  name: 'Resize, cache and reopen a table',
  group: 'Base widgets',
  size: .new(640, 470),
)
Widget baseTableLayout() => const CoreExample(child: _Layout());

class _Layout extends HookWidget {
  const _Layout();

  @override
  Widget build(BuildContext context) {
    final session = useState((number: 1, cache: false));
    return _Session(
      key: ValueKey(session.value.number),
      number: session.value.number,
      cache: session.value.cache,
      reopen: (cache) =>
          session.value = (number: session.value.number + 1, cache: cache),
    );
  }
}

class const _Session({
  super.key,
  required final int number,
  required final bool cache,
  required final ValueChanged<bool> reopen,
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const cacheId = 'docs.layout.parcels.v1';
    final table = useMemoized(
      () => TableController(
        id: cache ? cacheId : null,
        rowKey: 'id',
        rowResizable: true,
        columns: [
          const .new(prop: 'id', title: 'Box', width: 86, minWidth: 64),
          const .new(
            prop: 'kg',
            title: 'Weight',
            flex: 1,
            minWidth: 122,
            initialSortAscending: true,
          ),
        ],
        data: [
          {'id': 21, 'kg': 8},
          {'id': 36, 'kg': 1},
          {'id': 42, 'kg': 4},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);
    useListenable(table);
    // #endregion usage

    // #region commands
    final box = table.columns.first;
    final width = table.columnWidths['id'] ?? table.columnWidthOf(box)!;
    final height = table.rowHeights[21] ?? 40;
    return DemoPanel(
      commands: {
        'Wider': () => table.setColumnWidth('id', width + 24),
        'Taller': () => table.setRowHeight(21, height + 12),
        'Fit box': () {
          table.resetColumnWidth('id');
          table.resetRowHeight(21);
        },
        'Clear sizes': () {
          table.update(columnWidths: const {}, rowHeights: const {});
        },
        'Reopen': () => reopen(table.id != null),
        if (table.id == null)
          'Cache': () => table.id = cacheId
        else
          'Forget': () {
            table.clearCachedConfiguration();
            reopen(false);
          },
      },
      status:
          'Session $number · Box ${width.round()} px (min ${box.minWidth?.round()})\nRow 21: ${height.round()} px',
      child: Table(
        controller: table,
        style: const .new(
          height: 210,
          columnResizable: true,
          resizeHitSize: 10,
          resize: .new(onHover: .new(bgColor: .new(0x33087565))),
          rowResize: .new(onHover: .new(bgColor: .new(0x33087565))),
        ),
      ),
    );
    // #endregion commands
  }
}
