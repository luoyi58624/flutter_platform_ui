import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Share file commands across menus.
class M2MenusExample extends StatefulWidget {
  const M2MenusExample({super.key});

  @override
  State<M2MenusExample> createState() => _M2MenusExampleState();
}

class _M2MenusExampleState extends State<M2MenusExample> {
  bool starred = false;

  List<MenuItem> get actions => [
    M2MenuItem(
      title: starred ? 'Unstar' : 'Star',
      leading: Icons.star,
      onPressed: () => setState(() => starred = !starred),
    ),
    const M2MenuItem.divider(),
    const M2MenuItem(title: 'Print', disabled: true),
  ];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    children: [
      M2MenuBar(
        items: [M2MenuItem(title: 'File', children: actions)],
      ),
      M2ContextMenu(
        getMenus: () => actions,
        child: M2ListTile(
          leading: starred ? Icons.star : Icons.star_border,
          title: 'Trip.pdf',
          trailing: M2PopupMenu(
            getMenus: () => actions,
            child: const M2IconButton(
              icon: Icons.more_vert,
              tooltip: 'File actions',
            ),
          ),
        ),
      ),
      const M2Divider(),
      M2Menu(items: actions, autofocus: false),
    ],
  );
}
