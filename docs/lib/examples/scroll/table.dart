import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import 'action.dart';

/// Pinned rows and columns.
@Preview(name: 'Pinned rows and columns', group: 'Scroll', size: .new(640, 338))
Widget scrollTable() => const ScrollTable();

/// Compare a fixed target with any row without losing the current month.
class const ScrollTable({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region data
    final controller = useMemoized(
      () => TableController(
        rowKey: 'id',
        pinnedRowKeys: const ['Goal'],
        rowStyleBuilder: (row) => row.rowKey == 'Goal'
            ? const .new(bgColor: .new(0xffe5f6f1), color: .new(0xff075b50))
            : null,
        columns: [
          const .new(
            key: 'id',
            prop: 'id',
            title: 'ID',
            width: 80,
            fixed: .left,
          ),
          for (var m = 1; m <= 12; m++)
            .new(key: 'm$m', prop: 'm$m', title: 'M$m', width: 104),
        ],
        data: [
          {'id': 'Goal', for (var m = 1; m <= 12; m++) 'm$m': 5000 + 2 * m},
          for (var i = 1; i <= 1000; i++)
            {'id': i, for (var m = 1; m <= 12; m++) 'm$m': i * 10 + m},
        ],
      ),
    );
    useEffect(() => controller.dispose, [controller]);
    // #endregion data

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region actions
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'ID 1', run: () => controller.scrollTo(1)),
            Jump(label: 'ID 500', run: () => controller.scrollTo(500)),
          ],
        ),
        // #endregion actions
        // #region usage
        Table(
          controller: controller,
          style: const .new(
            height: 216,
            rowHeight: 36,
            headerHeight: 36,
            table: .new(bgColor: .new(0xffffffff), color: .new(0xff25364a)),
          ),
        ),
        // #endregion usage
      ],
    );
  }
}
