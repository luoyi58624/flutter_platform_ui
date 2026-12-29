import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Sort and select rows with custom cells.
class const BaseTableExample({super.key}) extends StatefulWidget {
  @override
  State<BaseTableExample> createState() => _BaseTableExampleState();
}

class _BaseTableExampleState extends State<BaseTableExample> {
  final table = TableController(
    rowKey: 'id',
    columns: [
      const .new(type: .checkbox, width: 42),
      const .new(prop: 'name', title: 'Item', flex: 1, minWidth: 82),
      .new(
        prop: 'size',
        title: 'KB',
        width: 92,
        sort: true,
        slotBuilder: (_, cell) {
          final size = cell.row['size'] as int;
          return Div(
            style: .new(
              color: .new(size > 100 ? 0xffb54c19 : 0xff09675b),
              fontWeight: .w600,
            ),
            child: size,
          );
        },
      ),
    ],
    data: [
      {'id': 1, 'name': 'Photo', 'size': 320},
      {'id': 2, 'name': 'Text', 'size': 8},
      {'id': 3, 'name': 'Icon', 'size': 64},
    ],
  );
  @override
  void dispose() {
    table.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Table(
    controller: table,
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
