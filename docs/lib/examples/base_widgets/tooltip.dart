import 'package:core_widgets/base_widgets.dart' show PopupMenu, Tooltip;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Hover hints and click menus.
class const BaseTooltipExample({super.key}) extends StatefulWidget {
  @override
  State<BaseTooltipExample> createState() => _BaseTooltipExampleState();
}

class _BaseTooltipExampleState extends State<BaseTooltipExample> {
  String action = 'Choose';

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 28,
    runSpacing: 14,
    children: [
      const Tooltip(
        message: 'Save a copy',
        child: Div(child: 'Help'),
      ),
      PopupMenu(
        menus: [
          for (final item in ['Copy', 'Move', 'Delete'])
            .new(
              title: item,
              disabled: item == 'Delete',
              onPressed: () => setState(() => action = item),
            ),
        ],
        child: Div(child: '$action +'),
      ),
    ],
  );
}
