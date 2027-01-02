import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import '../cores/start.dart' show CoreExample;

/// A table with nested fields and formatted distances.
@Preview(
  name: 'Read nested fields',
  group: 'Base widgets',
  size: .new(640, 184),
)
Widget baseTableBasic() => const CoreExample(child: BasicTableExample());

/// Read a nested field and format a number without changing the data.
class const BasicTableExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final table = useMemoized(
      () => TableController(
        rowKey: 'id',
        columns: [
          const .new(prop: 'route.name', title: 'Route'),
          .new(
            prop: 'km',
            title: 'Distance',
            initialSortAscending: true,
            slotBuilder: (_, cell) => '${cell.value} km',
          ),
        ],
        data: const [
          {
            'id': 31,
            'route': {'name': 'Lake'},
            'km': 12,
          },
          {
            'id': 46,
            'route': {'name': 'Park'},
            'km': 3,
          },
        ],
      ),
    );
    useEffect(() => table.dispose, [table]);

    return Table(controller: table);
    // #endregion usage
  }
}
