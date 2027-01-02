import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import '../cores/start.dart' show CoreExample;

/// Sort and select rows with custom cells.
@Preview(
  name: 'Sort and select rows with custom cells',
  group: 'Base widgets',
  size: .new(640, 296),
)
Widget baseTable() => const CoreExample(child: BaseTableExample());

/// Sort and select rows with custom cells.
class const BaseTableExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final table = useMemoized(
      () => TableController(
        rowKey: 'id',
        columns: [
          const .new(type: .checkbox),
          const .new(prop: 'name', title: 'Item', flex: 1, minWidth: 82),
          .new(
            prop: 'size',
            title: 'KB',
            width: 92,
            initialSortAscending: true,
            slotBuilder: (_, cell) {
              final size = cell.row['size'] as int;
              return SizeCell(kilobytes: size);
            },
          ),
        ],
        data: [
          {'id': 1, 'name': 'Photo', 'size': 320},
          {'id': 2, 'name': 'Text', 'size': 8},
          {'id': 3, 'name': 'Icon', 'size': 64},
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    return FileTable(controller: table);
    // #endregion usage
  }
}

// #region implementation
/// Share the header and stripe styles across file tables.
class const FileTable({super.key, required final TableController controller})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Table(
    controller: controller,
    style: const .new(
      height: 190,
      stripe: true,
      columnResizable: true,
      table: .new(bgColor: .new(0xffffffff), color: .new(0xff213152)),
      header: .new(bgColor: .new(0xffe6edfe), fontWeight: .w600),
      stripeRow: .new(bgColor: .new(0xfff2f6ff)),
    ),
  );
}

/// Highlight files larger than 100 KB.
class const SizeCell({super.key, required final int kilobytes})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      color: .new(kilobytes > 100 ? 0xffb54c19 : 0xff09675b),
      fontWeight: .w600,
    ),
    child: kilobytes,
  );
}
// #endregion implementation
