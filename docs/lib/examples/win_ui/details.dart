import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Sort and resize columns.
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
      .new(prop: 'name', title: 'Name', flex: 1, minWidth: 96, sort: true),
      .new(prop: 'size', title: 'KB', width: 94, sort: true, align: .end),
    ],
    data: const [
      {'id': 1, 'name': 'Cover.png', 'size': 128},
      {'id': 2, 'name': 'Plan.txt', 'size': 8},
      {'id': 3, 'name': 'Trip.pdf', 'size': 96},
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
