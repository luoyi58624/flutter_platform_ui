import 'package:core_widgets/base_widgets.dart'
    show Table, TableController, TableThemeData;
import 'package:core_widgets/cores.dart' show Div, Tokens;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useState, useFocusNode;

import '../cores/start.dart' show CoreExample;
import '../demo_panel.dart' show DemoPanel;

/// Compare inherited and explicit table styles.
@Preview(
  name: 'Compare inherited and explicit table styles',
  group: 'Base widgets',
  size: .new(640, 398),
)
Widget baseTableSkin() => const CoreExample(child: _Skin());

class _Skin extends HookWidget {
  const _Skin();

  @override
  Widget build(BuildContext context) {
    final focus = useFocusNode();
    final table = useMemoized(
      () => TableController(
        rowKey: 'plan',
        focusNode: focus,
        columns: [
          const .new(type: .checkbox),
          .new(type: .expanded, slotBuilder: (_, cell) => cell.row['limit']),
          const .new(prop: 'plan', title: 'Plan', flex: 1, sort: true),
        ],
        data: [
          {'plan': 'Free', 'limit': '1 project'},
          {'plan': 'Team', 'limit': '8 projects'},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    // #region usage
    final local = useState(false);
    final grid = useState(true);
    const shared = TableThemeData(
      rowStyle: .new(bgColor: .new(0xfff3f5ff)),
      currentRowStyle: .new(bgColor: .new(0xffdfe5ff)),
    );
    final theme = shared.merge(
      const .new(
        headerStyle: .new(bgColor: .new(0xff303960), color: .new(0xffffffff)),
      ),
    );
    return DemoPanel(
      commands: {
        local.value ? 'Use theme' : 'Local style': () =>
            local.value = !local.value,
        'Grid': local.value ? () => grid.value = !grid.value : null,
      },
      status: local.value ? 'Explicit TableStyle' : 'Inherited Tokens.table',
      child: SizedBox(
        height: 202,
        child: Div(
          style: .new(vars: {Tokens.table: theme}),
          child: Table(
            controller: table,
            style: !local.value
                ? null
                : .new(
                    rowHeight: 46,
                    headerHeight: 38,
                    controlHitSize: 32,
                    border: true,
                    frame: const .new(
                      border: .all(borderColor: .new(0xff88bcb3)),
                    ),
                    gridLines: grid.value,
                    horizontalGridLines: grid.value,
                    verticalGridLines: grid.value,
                    rowDivider: const .new(
                      border: .only(
                        borderBottom: .new(borderColor: .new(0xffc5dedb)),
                      ),
                    ),
                    columnDivider: const .new(
                      border: .only(
                        borderRight: .new(borderColor: .new(0xffc5dedb)),
                      ),
                    ),
                    table: const .new(color: .new(0xff154842)),
                    header: const .new(bgColor: .new(0xffdef4ee)),
                    headerCell: const .new(fontWeight: .w700),
                    currentRow: const .new(bgColor: .new(0xffedf9f6)),
                    selection: const .new(
                      width: 18,
                      height: 18,
                      alignment: .center,
                      bgColor: .new(0xffc4e7df),
                    ),
                    selectionActive: const .new(
                      color: .new(0xffffffff),
                      bgColor: .new(0xff087565),
                    ),
                    sort: const .new(
                      width: 20,
                      height: 18,
                      color: .new(0xff668783),
                    ),
                    sortActive: const .new(
                      color: .new(0xff00463b),
                      fontWeight: .w700,
                    ),
                    expand: const .new(color: .new(0xff087565)),
                  ),
            // #region controls
            icons: (
              check: '✓',
              remove: '–',
              expand: '▸',
              ascending: '↑',
              descending: '↓',
            ),
            unsortedIcon: '↕',
            labels: (
              selectAll: 'All plans',
              select: 'Plan',
              details: 'Limits',
              ascending: 'A to Z',
              descending: 'Z to A',
            ),
            checkboxBuilder: (checkbox) => Center(child: checkbox),
            expandButtonBuilder: (button) => Center(child: button),
            sortHeaderBuilder: (header) => Div(
              style: const .new(fontWeight: .w600),
              child: header,
            ),
            // #endregion controls
          ),
        ),
      ),
    );
    // #endregion usage
  }
}
