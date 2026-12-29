import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableRow;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show TableStyle;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useListenable;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Switch request states and restore selected keys.
@Preview(
  name: 'Switch request states and restore selected keys',
  group: 'Base widgets',
  size: .new(640, 440),
)
Widget baseTableStates() => const CoreExample(child: _States());

class _States extends HookWidget {
  const _States();

  @override
  Widget build(BuildContext context) {
    // #region usage
    const rows = <TableRow>[
      {'sku': 'Bag', 'qty': 8},
      {'sku': 'Cap', 'qty': 0},
    ];
    const skin = TableStyle(
      height: 152,
      rowHeight: 36,
      minColumnWidth: 74,
      cellPadding: .symmetric(horizontal: 7),
      emptyHeight: 96,
      empty: .new(bgColor: .new(0xfff2f5f9)),
      loading: .new(color: .new(0xff1454a5)),
      loadError: .new(color: .new(0xffa43721)),
    );
    final table = useMemoized(
      () => TableController(
        rowKey: 'sku',
        columns: const [
          .new(type: .checkbox),
          .new(prop: 'sku', title: 'Item', flex: 1),
          .new(
            prop: 'qty',
            title: 'Qty',
            width: 75,
            align: .right,
            resizable: false,
          ),
        ],
        data: rows,
      ),
    );
    useEffect(() => table.dispose, [table]);
    useListenable(table);

    void show(String phase) {
      table.update(
        data: phase == 'Data' ? rows : const [],
        emptyBuilder: (_, _) => switch (phase) {
          'Load' => Div(style: skin.loading, child: 'Loading…'),
          'Fail' => Div(style: skin.loadError, child: 'Request failed'),
          _ => 'No matches',
        },
      );
    }
    // #endregion usage

    // #region commands
    final qty = table.columns.last;
    final align = table.columnAlignOf(qty)?.name;
    final resize = table.columnResizableOf(qty) == true ? 'resizable' : 'fixed';
    bool soldOut(TableRow row) => row['qty'] == 0;
    return DemoPanel(
      commands: {
        for (final phase in ['Load', 'Fail', 'Empty', 'Data'])
          phase: () => show(phase),
        'Pick all': table.data.isEmpty ? null : () => table.selectAll(),
        'In stock': table.data.isEmpty
            ? null
            : () => table.unselectAll(where: soldOut),
        'Flip bag': table.data.isEmpty
            ? null
            : () => table.toggleSelection(rows.first),
      },
      status:
          'Picked ${table.selectedRows.length}/${table.selectedRowKeys.length}\nQty: $align · $resize · pad ${skin.cellHorizontalPadding.round()}',
      child: Table(controller: table, style: skin),
    );
    // #endregion commands
  }
}
