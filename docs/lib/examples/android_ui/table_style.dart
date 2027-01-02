import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState, useEffect;
import 'package:android_ui/android_ui.dart';

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show AndroidStartExample;

/// Customize the Material table without losing its interaction defaults.
@Preview(
  name: 'Material table density and theme',
  group: 'Material 2',
  size: .new(640, 394),
)
Widget m2TableStyle() => const AndroidStartExample(child: _Density());

class _Density extends HookWidget {
  const _Density();

  @override
  Widget build(BuildContext context) {
    final table = useMemoized(
      () => TableController(
        rowKey: 'item',
        columns: const [
          .new(type: .checkbox),
          .new(
            prop: 'item',
            title: 'Item',
            flex: 1,
            initialSortAscending: true,
          ),
        ],
        data: const [
          {'item': 'Coffee'},
          {'item': 'Toast'},
          {'item': 'Salad'},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    // #region usage
    final compact = useState(false);
    final count = useState(0);
    const theme = TableThemeData(
      headerStyle: .new(bgColor: .new(0xffe3eefc), color: .new(0xff203b64)),
      currentRowStyle: .new(bgColor: .new(0xffd8eee7)),
    );
    return DemoPanel(
      commands: {
        compact.value ? 'Default' : 'Compact': () =>
            compact.value = !compact.value,
      },
      status:
          'Picked ${count.value} · ${compact.value ? '36 px' : 'Default row height'}',
      child: SizedBox(
        height: 226,
        child: Div(
          style: .new(
            vars: {
              Tokens.table: AndroidTableThemeData(
                headerStyle: theme.headerStyle,
                currentRowStyle: theme.currentRowStyle,
                styleBuilder: (base) => !compact.value
                    ? base
                    : base.copyWith(
                        rowHeight: 36,
                        headerHeight: 40,
                        controlHitSize: 32,
                        stripe: true,
                        stripeRow: const Style(bgColor: .new(0xfff1f5fb)),
                      ),
              ),
            },
          ),
          child: Table(
            controller: table,
            event: .new(
              onSelectionChanged: (change) =>
                  count.value = change.controller.selectedRowCount,
            ),
          ),
        ),
      ),
    );
    // #endregion usage
  }
}
