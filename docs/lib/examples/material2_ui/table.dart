import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Select files and sort by size.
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
      .new(prop: 'name', title: 'File', minWidth: 80, flex: 1),
      .new(prop: 'size', title: 'KB', sort: true, width: 80, align: .end),
    ],
    data: const [
      {'id': 1, 'name': 'Poster', 'size': 240},
      {'id': 2, 'name': 'Ticket', 'size': 32},
      {'id': 3, 'name': 'Map', 'size': 128},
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
