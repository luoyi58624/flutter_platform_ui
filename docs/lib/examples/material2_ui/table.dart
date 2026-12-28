import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 勾选文件与按大小排序。
class M2TableExample extends StatefulWidget {
  const M2TableExample({super.key});

  @override
  State<M2TableExample> createState() => _M2TableExampleState();
}

class _M2TableExampleState extends State<M2TableExample> {
  final files = TableController(
    rowKey: 'id',
    columns: const [
      .new(type: .checkbox),
      .new(prop: 'name', title: '文件', minWidth: 80, flex: 1),
      .new(prop: 'size', title: 'KB', sort: true, width: 80, align: .end),
    ],
    data: const [
      {'id': 1, 'name': '海报', 'size': 240},
      {'id': 2, 'name': '票根', 'size': 32},
      {'id': 3, 'name': '地图', 'size': 128},
    ],
  );

  @override
  void dispose() {
    files.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => M2Table(controller: files, height: 260);
}
