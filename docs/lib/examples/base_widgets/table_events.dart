import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useState;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Inspect all twelve table events.
@Preview(
  name: 'Inspect all twelve table events',
  group: 'Base widgets',
  size: .new(640, 476),
)
Widget baseTableEvents() => const CoreExample(child: _Events());

class _Events extends HookWidget {
  const _Events();

  @override
  Widget build(BuildContext context) {
    final table = useMemoized(
      () => TableController(
        rowKey: 'id',
        columnReorderable: true,
        rowResizable: true,
        columns: [
          const .new(key: 'pick', type: .checkbox),
          .new(
            key: 'show',
            type: .expanded,
            slotBuilder: (_, cell) => 'ID ${cell.rowKey}',
          ),
          const .new(
            prop: 'name',
            title: 'Item',
            width: 116,
            initialSortAscending: true,
          ),
          const .new(prop: 'qty', title: 'Qty', flex: 1),
        ],
        data: [
          {'id': 7, 'name': 'Tea', 'qty': 8},
          {'id': 9, 'name': 'Milk', 'qty': 3},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    // #region usage
    final immediate = useState(false);
    final log = useState(<String>[]);
    void record(String line) => log.value = [line, ...log.value.take(2)];

    return DemoPanel(
      status: log.value.isEmpty
          ? 'Interact with the grid'
          : log.value.join('\n'),
      commands: {
        immediate.value ? 'Delayed' : 'Immediate': () =>
            immediate.value = !immediate.value,
        'Sort in code': () =>
            table.sort('name', ascending: table.sortState?.ascending != true),
        'Clear log': () => log.value = [],
      },
      child: Table(
        controller: table,
        immediateTap: immediate.value,
        style: const .new(height: 204, columnResizable: true),
        event: .new(
          onSort: (sort) => record('sort ${sort.columnKey}: ${sort.ascending}'),
          onClearSort: () => record('clear sort'),
          onSelectionChanged: (change) => record(
            'select ${change.row?.rowKey ?? "all"}: ${change.controller.selectedRowCount}',
          ),
          onCurrentChanged: (row) => record('current ${row?["id"]}'),
          onExpansionChanged: (row, open) =>
              record('details ${row["id"]}: $open'),
          onRowTap: (row) => record('tap ${row.rowKey}'),
          onRowDoubleTap: (row) => record('double ${row.rowKey}'),
          onRowSecondaryTap: (row, point) => record(
            'menu ${row.rowKey} @ ${point.dx.round()},${point.dy.round()}',
          ),
          onCellTap: (cell) => record('cell ${cell.columnKey}: ${cell.value}'),
          onColumnOrderChanged: (keys) => record('order ${keys.join(" ")}'),
          onColumnWidthsChanged: (sizes) => record('widths ${sizes.length}'),
          onRowHeightsChanged: (sizes) => record('heights ${sizes.length}'),
        ),
      ),
    );
    // #endregion usage
  }
}
