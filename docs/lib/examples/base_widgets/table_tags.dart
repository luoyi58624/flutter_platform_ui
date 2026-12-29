import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableCell;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useState;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Render status codes and inspect raw cells.
@Preview(
  name: 'Render status codes and inspect raw cells',
  group: 'Base widgets',
  size: .new(640, 420),
)
Widget baseTableTags() => const CoreExample(child: _Tags());

class _Tags extends HookWidget {
  const _Tags();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final info = useState('Tap a cell to inspect its value');
    final wrap = useState(false);
    final table = useMemoized(
      () => TableController(
        rowKey: 'job',
        columns: [
          const .new(type: .index, index: 41, indexTextAlign: .right),
          const .new(prop: 'job', title: 'Build', flex: 1, showOverflow: true),
          .new(
            prop: 'state',
            title: 'Status',
            width: 105,
            headerAlign: .center,
            tagOptions: const [
              .new(
                value: 1,
                label: 'Ready',
                type: 'ok',
                color: .new(0xff087565),
                meta: 'publish',
              ),
              .new(
                value: 2,
                label: 'Retry',
                type: 'warn',
                color: .new(0xffad4c14),
                style: .new(fontWeight: .w700),
                meta: 'rebuild',
              ),
            ],
            slotBuilder: (_, cell) => _Status(cell: cell),
          ),
          .new(
            prop: 'time',
            title: 'Time',
            width: 88,
            align: .right,
            cellStyleBuilder: (cell) => (cell.value as int) > 60
                ? const .new(color: .new(0xffad4c14), fontWeight: .w600)
                : null,
            formatter: (value, _) => '${value}s',
          ),
        ],
        rowStyleBuilder: (row) => row.row['state'] == 2
            ? const .new(bgColor: .new(0xfffff3e6))
            : null,
        data: [
          {
            'job': 'Release candidate for the mobile app',
            'state': 1,
            'time': 21,
          },
          {'job': 'Web', 'state': 2, 'time': 93},
          {'job': 'SDK', 'state': 0, 'time': 12},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    return DemoPanel(
      status: info.value,
      commands: {
        wrap.value ? 'Ellipsis' : 'Wrap': () {
          wrap.value = !wrap.value;
          table.columns = [
            table.columns.first,
            .new(
              prop: 'job',
              title: 'Build',
              flex: 1,
              showOverflow: !wrap.value,
            ),
            ...table.columns.skip(2),
          ];
        },
        'Inspect time': () {
          final column = table.columns.last;
          final value = table.valueOf(table.rowByKey('Web')!, column);
          info.value = '${table.columnKeyOf(column, 3)} = $value (raw)';
        },
      },
      child: Table(
        controller: table,
        style: const .new(
          height: 212,
          autoRowHeight: true,
          cellPadding: .all(6),
        ),
        event: .new(
          onCellTap: (cell) {
            info.value =
                '[${cell.rowIndex}, ${cell.columnIndex}] ${cell.columnKey} = ${cell.value}';
          },
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// The metadata belongs to the app. Unknown values get a neutral fallback.
class const _Status({required final TableCell cell}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tag = cell.column.tagOptions!
        .where((it) => it.value == cell.value)
        .firstOrNull;
    if (tag == null) return const Div(child: 'Unknown');
    return Center(
      child: Div(
        semantics: .new(label: '${tag.type}: ${tag.meta}'),
        style: tag.style?.copyWith(color: tag.color) ?? .new(color: tag.color),
        child: tag.label,
      ),
    );
  }
}
// #endregion implementation
