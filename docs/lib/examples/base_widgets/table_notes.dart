import 'package:core_widgets/base_widgets.dart'
    show Button, Table, TableCell, TableController;
import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import '../cores/start.dart' show CoreExample;

/// Save an edited note to the right order after sorting.
@Preview(
  name: 'Edit an expanded row',
  group: 'Base widgets',
  size: .new(640, 312),
)
Widget baseTableNotes() => const CoreExample(child: OrderTableExample());

/// Edit a delivery note below its row, even after sorting by order ID.
class const OrderTableExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final table = useMemoized(
      () => TableController(
        rowKey: 'id',
        data: const [
          {'id': 42, 'note': 'Ring twice'},
          {'id': 17, 'note': 'Side door'},
        ],
        columns: [
          .new(
            type: .expanded,
            slotBuilder: (_, cell) => NoteEditor(cell: cell),
          ),
          const .new(
            prop: 'id',
            title: 'ID',
            initialSortAscending: true,
            width: 64,
          ),
          const .new(prop: 'note', title: 'Note'),
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    return Table(
      controller: table,
      style: const .new(height: 252, autoRowHeight: true, rowHeight: 36),
    );
    // #endregion usage
  }
}

// #region implementation
/// Only Save writes to the table. Collapsing discards the local draft.
class const NoteEditor({super.key, required final TableCell cell})
    extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final editor = useMemoized(GlobalKey<EditableState>.new);
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Editable(
            key: editor,
            initialText: cell.row['note'] as String,
            placeholder: 'Add a note',
            maxLine: 3,
            style: const .new(padding: .all(8), bgColor: .new(0xffe5f6f1)),
          ),
        ),
        Button(
          style: const .new(
            padding: .all(8),
            bgColor: .new(0xff075b50),
            color: .new(0xffffffff),
          ),
          onTap: (_) {
            final table = cell.controller;
            final note = editor.currentState!.text;
            table.update(
              data: [
                for (final row in table.data)
                  if (table.rowKeyOf(row) == cell.rowKey)
                    {...row, 'note': note}
                  else
                    row,
              ],
            );
            table.collapse(cell.row);
          },
          child: 'Save',
        ),
      ],
    );
  }
}
// #endregion implementation
