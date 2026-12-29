import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Use file and context menus.
class WinMenusExample extends StatefulWidget {
  const WinMenusExample({super.key});

  @override
  State<WinMenusExample> createState() => _WinMenusExampleState();
}

class _WinMenusExampleState extends State<WinMenusExample> {
  bool pinned = false;

  List<MenuItem> get actions => [
    .new(
      title: pinned ? 'Unpin' : 'Pin',
      onPressed: () => setState(() => pinned = !pinned),
    ),
    const .divider(),
    const .new(title: 'Share', disabled: true),
  ];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      WinMenuBar(
        items: [.new(title: 'File', children: actions)],
      ),
      WinContextMenu(
        getItems: () => actions,
        child: WinListItem(
          title: 'Plan.txt',
          leading: const WinStockIcon(.text),
          trailing: WinMenuButton(
            tooltip: 'More',
            getItems: () => actions,
            child: const WinIcon(.more),
          ),
          subtitle: pinned ? 'Pinned' : 'Not pinned',
        ),
      ),
      WinPopupMenu(
        getItems: () => actions,
        child: const Text('File actions ▾'),
      ),
      WinMenu(items: actions, autofocus: false),
    ],
  );
}
