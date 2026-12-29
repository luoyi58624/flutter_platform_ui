import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Reorder a list by dragging.
class const WinSortExample({super.key}) extends StatefulWidget {
  @override
  State<WinSortExample> createState() => _WinSortExampleState();
}

class _WinSortExampleState extends State<WinSortExample> {
  final names = ['Draft', 'Review', 'Export', 'Publish'];
  Set<String> selected = {'Draft'};

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      SizedBox(
        height: 158,
        child: WinDragListBox<String>(
          options: [for (final name in names) .new(value: name)],
          selected: selected,
          onChanged: (v) => setState(() => selected = v),
          onReorder: (name, index) => setState(() {
            names.remove(name);
            names.insert(index, name);
          }),
        ),
      ),
      Text('First: ${names.first}'),
    ],
  );
}
