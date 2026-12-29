import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import 'action.dart';

class const ScrollTable({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region data
    final controller = useMemoized(
      () => TableController(
        rowKey: 'id',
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
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'ID 1', run: () => controller.scrollTo(1)),
            Jump(label: 'ID 500', run: () => controller.scrollTo(500)),
          ],
        ),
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
