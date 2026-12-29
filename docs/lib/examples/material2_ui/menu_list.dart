import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Grouped menu with nested commands.
class const M2MenuListExample({super.key}) extends StatefulWidget {
  @override
  State<M2MenuListExample> createState() => _M2MenuListExampleState();
}

class _M2MenuListExampleState extends State<M2MenuListExample> {
  String action = 'Ready';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 220,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        M2Menu(
          autofocus: false,
          items: [
            const M2MenuItem.group(title: 'Document'),
            M2MenuItem(
              title: 'Save',
              onPressed: () => setState(() => action = 'Saved'),
            ),
            M2MenuItem(
              title: 'Export',
              children: [
                for (final ext in ['PDF', 'PNG'])
                  M2MenuItem(
                    title: ext,
                    onPressed: () => setState(() => action = 'Export: $ext'),
                  ),
              ],
            ),
            const M2MenuItem.divider(),
            const M2MenuItem(title: 'Delete', disabled: true),
          ],
        ),
        Text(action),
      ],
    ),
  );
}
