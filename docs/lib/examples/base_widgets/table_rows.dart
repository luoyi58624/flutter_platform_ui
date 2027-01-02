import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableRow;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useListenable, useFocusNode;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Select, pin and expand rows by key.
@Preview(
  name: 'Select, pin and expand rows by key',
  group: 'Base widgets',
  size: .new(640, 486),
)
Widget baseTableRows() => const CoreExample(child: _Rows());

class _Rows extends HookWidget {
  const _Rows();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final focus = useFocusNode();
    bool available(TableRow row) => row['id'] != 3;
    final table = useMemoized(
      () => TableController(
        rowKey: 'id',
        focusNode: focus,
        columns: [
          .new(type: .checkbox, selectable: available),
          .new(
            type: .expanded,
            expandable: available,
            slotBuilder: (_, cell) =>
                'Seat ${cell.rowKey} · ${cell.row["fare"]}',
          ),
          const .new(
            prop: 'name',
            title: 'Seat',
            flex: 1,
            initialSortAscending: true,
          ),
        ],
        data: [
          {'id': 1, 'name': 'Window', 'fare': '12 USD'},
          {'id': 2, 'name': 'Aisle', 'fare': '10 USD'},
          {'id': 3, 'name': 'Locked'},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);
    useListenable(table);
    final check = table.columns.first;
    final eligible = check.selectable;
    final row = table.currentRow ?? table.rowByKey(1)!;
    final key = table.rowKeyOf(row);
    final picked = table.isSelected(row);
    final open = table.isExpanded(row);
    final pinned = table.pinnedRowKeys.contains(key);
    // #endregion usage

    // #region commands
    return DemoPanel(
      commands: {
        'Focus': () {
          table.currentRowKey = key;
          focus.requestFocus();
        },
        picked ? 'Unpick' : 'Pick': !table.isSelectable(row, check)
            ? null
            : () {
                if (picked) {
                  table.unselect(row);
                } else {
                  table.select(row);
                }
              },
        'All / none': table.hasSelectableRows(where: eligible)
            ? () => table.toggleAllSelection(where: eligible)
            : null,
        pinned ? 'Unpin' : 'Pin': () =>
            table.pinnedRowKeys = pinned ? [] : [key],
        open ? 'Close' : 'Details': available(row)
            ? () => table.toggleExpansion(row)
            : null,
        'Reset': () {
          table.currentRowKey = null;
          table.pinnedRowKeys = [];
          table.unselectAll();
          table.collapseAll();
        },
      },
      status:
          'Target: $key · ${table.selectionState(where: eligible).name}\nOpen: ${table.expandedRows.length}/${table.expandedRowKeys.length} · Picked: ${table.selectedRowKeys.length}',
      child: Table(
        controller: table,
        style: const .new(
          height: 202,
          currentRow: .new(bgColor: .new(0xffdcf5ec)),
          expanded: .new(padding: .all(8), color: .new(0xff075c52)),
        ),
      ),
    );
    // #endregion commands
  }
}
