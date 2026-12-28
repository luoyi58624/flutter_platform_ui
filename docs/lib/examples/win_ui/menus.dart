import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 文件菜单与右键菜单。
class WinMenusExample extends StatefulWidget {
  const WinMenusExample({super.key});

  @override
  State<WinMenusExample> createState() => _WinMenusExampleState();
}

class _WinMenusExampleState extends State<WinMenusExample> {
  bool pinned = false;

  List<MenuItem> get actions => [
    .new(title: pinned ? '取消固定' : '固定', onPressed: () => setState(() => pinned = !pinned)),
    const .divider(),
    const .new(title: '共享', disabled: true),
  ];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      WinMenuBar(
        items: [.new(title: '文件(F)', children: actions)],
      ),
      WinContextMenu(
        getItems: () => actions,
        child: WinListItem(
          title: '计划.txt',
          leading: const WinStockIcon(.text),
          trailing: WinMenuButton(tooltip: '更多操作', getItems: () => actions, child: const WinIcon(.more)),
          subtitle: pinned ? '已固定' : '未固定',
        ),
      ),
      WinPopupMenu(getItems: () => actions, child: const Text('文件操作 ▾')),
      WinMenu(items: actions, autofocus: false),
    ],
  );
}
