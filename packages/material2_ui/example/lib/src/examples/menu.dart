import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 常驻命令菜单展示分组、禁用、选中、快捷键与多层菜单。
class MenuExample extends StatefulWidget {
  const MenuExample({super.key});

  @override
  State<MenuExample> createState() => _MenuExampleState();
}

class _MenuExampleState extends State<MenuExample> {
  String _sort = '修改时间';
  String _last = '尚未执行命令';

  void _report(String value) {
    setState(() => _last = value);
    M2Message.show(context, value);
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '命令与层级',
    child: Column(
      crossAxisAlignment: .start,
      spacing: 12,
      children: [
        Div(child: _last),
        M2Menu(
          autofocus: false,
          viewportPadding: EdgeInsets.all(8),
          items: [
            M2MenuItem.group(title: '文件操作'),
            M2MenuItem(
              title: '复制链接',
              leading: Icons.content_copy,
              shortcut: Shortcut.copy,
              onPressed: () => _report('执行命令：复制链接'),
            ),
            M2MenuItem(title: '重命名', leading: Icons.edit, disabled: true),
            M2MenuItem.divider(),
            M2MenuItem(
              title: '排序方式',
              leading: Icons.sort,
              children: [
                for (final sort in ['名称', '修改时间', '大小'])
                  M2MenuItem(
                    title: sort,
                    selected: _sort == sort,
                    onPressed: () {
                      setState(() => _sort = sort);
                      _report('按$_sort排序');
                    },
                  ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}
