import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableRow, TableSort;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useListenable;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Compare local and server sorting.
@Preview(
  name: 'Compare local and server sorting',
  group: 'Base widgets',
  size: .new(640, 412),
)
Widget baseTableSort() => const CoreExample(child: _Sort());

class _Sort extends HookWidget {
  const _Sort();

  @override
  Widget build(BuildContext context) {
    // #region usage
    const jobs = <TableRow>[
      {'task': 'Pack', 'rank': 'Mid'},
      {'task': 'Test', 'rank': 'High'},
      {'task': 'Ship', 'rank': 'Low'},
      {'task': 'Fix', 'rank': 'High'},
    ];
    const ranks = ['Low', 'Mid', 'High'];
    int compare(TableRow a, TableRow b) => ranks
        .indexOf(a['rank'] as String)
        .compareTo(ranks.indexOf(b['rank'] as String));

    final table = useMemoized(
      () => TableController(
        rowKey: 'task',
        columns: [
          const .new(prop: 'task', title: 'Task', flex: 1),
          .new(
            prop: 'rank',
            title: 'Priority',
            width: 126,
            sort: true,
            initialSortAscending: false,
            key: 'priority_id',
            sorter: compare,
          ),
        ],
        data: jobs,
      ),
    );
    useEffect(() => table.dispose, [table]);
    useListenable(table);
    // #endregion usage

    // #region server
    // Simulate a backend response. The server also breaks ties by task name.
    void load(TableSort? order) {
      if (table.localSort) return;
      final rows = jobs.toList();
      if (order != null) {
        rows.sort((a, b) {
          final delta = compare(a, b);
          if (delta == 0) {
            return (a['task'] as String).compareTo(b['task'] as String);
          }
          return order.ascending ? delta : -delta;
        });
      }
      table.update(data: rows);
    }

    final first = table.sortedRows(table.data).first['task'];
    final field = table.columns.last.key;
    final direction = switch (table.sortState?.ascending) {
      true => 'asc',
      false => 'desc',
      null => 'none',
    };
    return DemoPanel(
      status: table.localSort
          ? 'Local · $direction · first: $first'
          : 'Server · $field: $direction · first: $first',
      commands: {
        table.localSort ? 'Server' : 'Local': () {
          table.update(localSort: !table.localSort, data: jobs);
          load(table.sortState);
        },
        table.sortRequired ? 'Optional' : 'Required': () {
          table.update(sortRequired: !table.sortRequired);
          if (table.sortRequired && table.sortState == null) {
            table.sort('priority_id', ascending: false);
            load(table.sortState);
          }
        },
        'Clear': table.sortRequired
            ? null
            : () {
                table.clearSort();
                load(null);
              },
      },
      child: Table(
        controller: table,
        style: const .new(height: 208),
        event: .new(onSort: load, onClearSort: () => load(null)),
      ),
    );
    // #endregion server
  }
}
