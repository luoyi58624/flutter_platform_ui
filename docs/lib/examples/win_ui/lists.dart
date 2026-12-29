import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Share a selection across list and grid views.
class const WinListsExample({super.key}) extends StatefulWidget {
  @override
  State<WinListsExample> createState() => _WinListsExampleState();
}

class _WinListsExampleState extends State<WinListsExample> {
  static const options = <SelectOption<String>>[
    .new(value: 'Blue'),
    .new(value: 'Green'),
    .new(value: 'Red'),
    .new(value: 'Gold'),
  ];
  Set<String> selected = {'Blue'};
  bool grid = false;
  void change(Set<String> values) => setState(() => selected = values);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      WinSwitch(
        label: 'Grid',
        value: grid,
        onChanged: (v) => setState(() => grid = v),
      ),
      SizedBox(
        height: 152,
        child: grid
            ? WinGridView<String>(
                options: options,
                selected: selected,
                onChanged: change,
                mode: .extended,
                minItemWidth: 84,
                itemHeight: 56,
                itemBuilder: (_, item) => Center(child: Text(item.value)),
              )
            : WinListBox<String>(
                options: options,
                selected: selected,
                onChanged: change,
                mode: .checked,
              ),
      ),
      Text('Selected: ${selected.length}'),
    ],
  );
}
