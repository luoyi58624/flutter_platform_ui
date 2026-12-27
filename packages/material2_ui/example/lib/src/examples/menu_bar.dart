import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 顶层切换复用菜单栏，子命令和导出级联仍使用同一份 MenuItem 数据。
class MenuBarExample extends StatefulWidget {
  const MenuBarExample({super.key});
  @override
  State<MenuBarExample> createState() => _MenuBarExampleState();
}

class _MenuBarExampleState extends State<MenuBarExample> {
  String _lastCommand = '尚未执行命令';
  void _record(String command) => setState(() => _lastCommand = command);
  @override
  Widget build(BuildContext context) => MyCard(
    title: '文件操作',
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        M2MenuBar(
          items: [
            M2MenuItem(
              title: '文件',
              children: [
                M2MenuItem(title: '新建行程', leading: Icons.add, onPressed: () => _record('新建行程')),
                M2MenuItem(title: '保存', leading: Icons.save, shortcut: Shortcut.save, onPressed: () => _record('保存')),
                M2MenuItem.divider(),
                M2MenuItem(
                  title: '导出',
                  children: [
                    M2MenuItem(title: 'PDF', onPressed: () => _record('导出 PDF')),
                    M2MenuItem(title: '图片', onPressed: () => _record('导出图片')),
                  ],
                ),
              ],
            ),
            M2MenuItem(
              title: '编辑',
              children: [
                M2MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => _record('复制')),
                M2MenuItem(title: '粘贴', disabled: true, shortcut: Shortcut.paste),
              ],
            ),
            M2MenuItem(
              title: '帮助',
              children: [M2MenuItem(title: '关于', onPressed: () => _record('关于 Material 2'))],
            ),
          ],
        ),
        Div(child: '最近命令：$_lastCommand'),
      ],
    ),
  );
}
