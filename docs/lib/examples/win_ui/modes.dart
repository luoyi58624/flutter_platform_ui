import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Selector bar and a responsive radio grid.
class const WinModesExample({super.key}) extends StatefulWidget {
  @override
  State<WinModesExample> createState() => _WinModesExampleState();
}

class _WinModesExampleState extends State<WinModesExample> {
  String? view = 'Grid';
  String? order = 'Name';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 18,
    children: [
      WinSelectorBar<String>(
        value: view,
        options: const [
          .new(value: 'Grid'),
          .new(value: 'List'),
        ],
        onChanged: (v) => setState(() => view = v),
      ),
      WinRadioButtons<String>(
        value: order,
        maxColumns: 3,
        minColumnWidth: 90,
        options: const [
          .new(value: 'Name'),
          .new(value: 'Size'),
          .new(value: 'Type', disabled: true),
        ],
        onChanged: (v) => setState(() => order = v),
      ),
      Text('$view / $order'),
    ],
  );
}
