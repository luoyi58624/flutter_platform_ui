import 'package:core_widgets/base_widgets.dart'
    show Button, Table, TableController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookBuilder, HookWidget, useEffect, useListenable, useMemoized;

import '../cores/start.dart' show CoreExample;

/// Filter stock, keep selected rows and recalculate the total.
@Preview(
  name: 'Filter and total stock',
  group: 'Base widgets',
  size: .new(640, 360),
)
Widget baseTableStock() => const CoreExample(child: StockTableExample());

/// Keep selected IDs across filters, but total only the current rows.
class const StockTableExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const stock = [
      {'id': 12, 'item': 'Pen', 'qty': 14},
      {'id': 24, 'item': 'Ink', 'qty': 3},
      {'id': 37, 'item': 'Pad', 'qty': 0},
    ];
    final table = useMemoized(
      () => TableController(
        rowKey: 'id',
        data: stock,
        columns: [
          .new(type: .checkbox, selectable: (row) => row['qty'] != 0),
          const .new(prop: 'item', title: 'Item'),
          const .new(prop: 'qty', title: 'Qty', align: .right),
        ],
        emptyBuilder: (_, _) => 'No matches',
        summaryBuilder: (_, cell) => switch (cell.columnKey) {
          'item' => 'Total',
          'qty' => cell.data.fold<int>(0, (n, row) => n + (row['qty'] as int)),
          _ => null,
        },
      ),
    );
    useEffect(() => table.dispose, [table]);
    // #endregion usage

    // #region filters
    const action = Style(
      fontSize: 13,
      padding: .symmetric(horizontal: 6, vertical: 5),
      color: .new(0xff075b50),
      bgColor: .new(0xffd6f1eb),
      onTap: .new(opacity: .7),
    );
    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          alignment: .center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Button(
              style: action,
              onTap: (_) => table.update(data: stock),
              child: 'All',
            ),
            Button(
              style: action,
              onTap: (_) => table.update(
                data: stock.where((row) => (row['qty'] as int) < 5),
              ),
              child: 'Low',
            ),
            Button(
              style: action,
              onTap: (_) => table.update(
                data: stock.where((row) => (row['qty'] as int) > 20),
              ),
              child: 'Over 20',
            ),
          ],
        ),
        Table(
          controller: table,
          style: const .new(
            height: 180,
            rowHeight: 36,
            summary: .new(bgColor: .new(0xffe5f6f1), color: .new(0xff075b50)),
          ),
        ),
        HookBuilder(
          builder: (_) {
            useListenable(table);
            final here = table.selectedRowCount;
            final total = table.selectedRowKeys.length;
            return Wrap(
              alignment: .center,
              crossAxisAlignment: .center,
              spacing: 16,
              runSpacing: 8,
              children: [
                Div(child: 'Picked: $here / $total'),
                Button(
                  style: action,
                  onTap: (_) => table.unselectAll(),
                  child: 'Clear',
                ),
              ],
            );
          },
        ),
      ],
    );
    // #endregion filters
  }
}
