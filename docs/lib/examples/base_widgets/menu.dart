import 'package:core_widgets/base_widgets.dart' show ContextMenu, MenuBar;
import 'package:core_widgets/cores.dart' show Div, MenuItem;
import 'package:core_widgets/flutter_widgets.dart';

/// Share a command list with a context menu.
class const BaseMenuExample({super.key}) extends StatefulWidget {
  @override
  State<BaseMenuExample> createState() => _BaseMenuExampleState();
}

class _BaseMenuExampleState extends State<BaseMenuExample> {
  bool saved = false;
  List<MenuItem> get items => [
    .new(
      title: saved ? 'Unsave' : 'Save',
      onPressed: () => setState(() => saved = !saved),
    ),
    const .divider(),
    const .new(title: 'Print', disabled: true),
  ];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      MenuBar(
        items: [.new(title: 'File', children: items)],
        itemStyle: const .new(padding: .all(9), onHover: .new(opacity: .65)),
      ),
      ContextMenu(
        getMenus: () => items,
        child: Div(
          style: .new(
            width: 340,
            height: 148,
            alignment: .center,
            borderRadius: .circular(12),
            bgColor: const .new(0xffebf2fe),
            color: const .new(0xff244787),
          ),
          child: saved ? 'Saved' : 'Right-click here',
        ),
      ),
    ],
  );
}
