import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableHeaderCellScope;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useListenable;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Group headers and expose sort commands.
@Preview(
  name: 'Group headers and expose sort commands',
  group: 'Base widgets',
  size: .new(640, 414),
)
Widget baseTableHeaders() => const CoreExample(child: _Headers());

class _Headers extends HookWidget {
  const _Headers();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final table = useMemoized(
      () => TableController(
        rowKey: 'city',
        columns: [
          const .new(prop: 'city', title: 'City', flex: 1),
          .new(
            key: 'week',
            title: 'This week',
            children: [
              const .new(prop: 'low', title: 'Low', width: 80, align: .right),
              .new(
                prop: 'high',
                width: 182,
                sort: true,
                align: .right,
                headerBuilder: (_, header) => 'High °C',
                headerStyle: const .new(color: .new(0xff125d92)),
              ),
            ],
          ),
        ],
        data: [
          {'city': 'Lima', 'low': 16, 'high': 21},
          {'city': 'Oslo', 'low': 4, 'high': 9},
          {'city': 'Kyoto', 'low': 12, 'high': 23},
        ],
        headerCellBuilder: (_, scope) => _Header(scope: scope),
      ),
    );
    useEffect(() => table.dispose, [table]);
    useListenable(table);

    return DemoPanel(
      commands: {
        'Low': () => table.toggleColumnVisible('low'),
        'Reverse': () => table.moveColumnTo('week/high', 0),
        'Restore': () => table.setColumnOrder(['week/low']),
        'Header': () => table.showHeader = !table.showHeader,
      },
      status:
          'Visible: ${table.visibleColumns.length} · Sort: ${table.sortState?.columnKey ?? "none"}',
      child: Table(
        controller: table,
        style: const .new(
          height: 212,
          cellPadding: .symmetric(horizontal: 8),
          groupHeader: .new(bgColor: .new(0xffe3f0ff), fontWeight: .w600),
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Keep built-in cells unless a group or a sortable leaf needs its own layout.
class const _Header({required final TableHeaderCellScope scope})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (scope.isGroup) {
      return Center(
        child: Div(child: '${scope.header.column.title} (${scope.columnSpan})'),
      );
    }
    if (!scope.sortable) return scope.defaultCell;
    return Row(
      mainAxisAlignment: .spaceEvenly,
      children: [
        Flexible(
          child: Div(
            event: .new(onTap: (_) => scope.toggleSort!()),
            child: scope.content,
          ),
        ),
        for (final up in [true, false])
          Div(
            event: .new(onTap: (_) => scope.sort!(up)),
            style: .new(
              padding: const .all(5),
              color: .new(
                scope.sorted && scope.ascending == up ? 0xff087565 : 0xff708399,
              ),
              fontWeight: .w700,
            ),
            child: up ? '↑' : '↓',
          ),
        if (scope.clearSort != null)
          Div(
            event: .new(onTap: (_) => scope.clearSort!()),
            child: '×',
          ),
      ],
    );
  }
}
// #endregion implementation
