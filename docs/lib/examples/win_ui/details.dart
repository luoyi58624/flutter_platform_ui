import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 排序与调整列宽。
class WinDetailsExample extends StatefulWidget {
  const WinDetailsExample({super.key});

  @override
  State<WinDetailsExample> createState() => _WinDetailsExampleState();
}

class _WinDetailsExampleState extends State<WinDetailsExample> {
  final files = TableController(
    rowKey: 'id',
    headerCellBuilder: WinDetailsHeader.buildCell,
    columns: const [
      .new(prop: 'name', title: '文件名', flex: 1, minWidth: 96, sort: true),
      .new(prop: 'size', title: '大小 (KB)', width: 94, sort: true, align: .end),
    ],
    data: const [
      {'id': 1, 'name': '封面.png', 'size': 128},
      {'id': 2, 'name': '计划.txt', 'size': 8},
      {'id': 3, 'name': '行程.pdf', 'size': 96},
    ],
  );

  @override
  void dispose() {
    files.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WinDetailsView(controller: files);
}
