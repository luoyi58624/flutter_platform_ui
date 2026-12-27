import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/flutter_widgets.dart';

import 'action.dart';

class const ScrollTable({super.key}) extends StatefulWidget {
  @override
  State<ScrollTable> createState() => _TableState();
}

class _TableState extends State<ScrollTable> {
  // #region data
  final controller = TableController(
    rowKey: 'id',
    columns: [
      const .new(key: 'id', prop: 'id', title: '编号', width: 80, fixed: .left),
      for (var m = 1; m <= 12; m++)
        .new(key: 'm$m', prop: 'm$m', title: '$m 月', width: 104),
    ],
    data: [
      for (var i = 1; i <= 1000; i++)
        {'id': i, for (var m = 1; m <= 12; m++) 'm$m': i * 10 + m},
    ],
  );
  // #endregion data

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Wrap(
        spacing: 8,
        children: [
          Jump(label: '编号 1', run: () => controller.scrollTo(1)),
          Jump(label: '编号 500', run: () => controller.scrollTo(500)),
        ],
      ),
      Table(
        controller: controller,
        style: const .new(
          height: 216,
          rowHeight: 36,
          headerHeight: 36,
          table: .new(bgColor: .new(0xffffffff), color: .new(0xff25364a)),
        ),
      ),
    ],
  );
}
