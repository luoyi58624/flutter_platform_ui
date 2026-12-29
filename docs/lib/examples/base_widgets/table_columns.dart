import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableColumn;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useListenable;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Reorder, hide and freeze columns.
@Preview(
  name: 'Reorder, hide and freeze columns',
  group: 'Base widgets',
  size: .new(640, 468),
)
Widget baseTableColumns() => const CoreExample(child: _Columns());

class _Columns extends HookWidget {
  const _Columns();

  @override
  Widget build(BuildContext context) {
    // #region usage
    const columns = <TableColumn>[
      .new(key: 'code', prop: 'code', title: 'ID', width: 80, resizable: false),
      .new(prop: 'route', title: 'Route', width: 220),
      .new(prop: 'gate', title: 'Gate', width: 125),
      .new(prop: 'time', title: 'Time', width: 150),
      .new(prop: 'zone', title: 'Zone', width: 110, visible: false),
    ];
    final table = useMemoized(
      () => TableController(
        columns: columns,
        columnReorderable: true,
        rowKey: 'code',
        data: [
          {
            'code': 84,
            'route': 'Bay Point',
            'gate': 'E',
            'time': '08:30',
            'zone': 'B',
          },
          {
            'code': 35,
            'route': 'Airport',
            'gate': 'N',
            'time': '09:20',
            'zone': 'A',
          },
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);
    useListenable(table);

    final zone = table.columnVisibility['zone'] == true;
    final code = table.columns.firstWhere((it) => it.key == 'code');
    final width = table.columnWidths['code'] ?? table.columnWidthOf(code);
    return DemoPanel(
      commands: {
        zone ? 'Hide zone' : 'Show zone': () =>
            table.setColumnVisible('zone', !zone),
        'Time first': () => table.setColumnOrder(['time', 'code']),
        'ID left': () => table.setColumnFixed('code', .left),
        'ID right': () => table.setColumnFixed('code', .right),
        'Free ID': () => table.setColumnFixed('code', null),
        'Reset': () => table.update(columns: columns, columnWidths: {}),
      },
      status:
          '${table.columnOrderKeys.join(" / ")}\nID: ${code.fixed?.name ?? "free"} · ${width?.round()} px',
      child: Table(
        controller: table,
        style: const .new(
          height: 144,
          columnResizable: true,
          draggingHeaderCell: .new(bgColor: .new(0xffc2eee2)),
          fixedDividerColor: .new(0xff087565),
          fixedDividerWidth: 2,
          fixedColumnShadow: [.new(color: .new(0x20001638), blurRadius: 8)],
        ),
      ),
    );
    // #endregion usage
  }
}
