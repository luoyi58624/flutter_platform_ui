import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 文件浏览器。行点击、键盘和外部命令共享一个控制器，收起目录不丢失工作文件。
class TreeExample extends StatefulWidget {
  const TreeExample({super.key});

  @override
  State<TreeExample> createState() => _TreeExampleState();
}

class _TreeExampleState extends State<TreeExample> {
  final _project = TreeController(
    expandedKeys: const ['lib'],
    selectedKey: 'lib/main.dart',
    items: const [
      TreeItem(
        value: 'assets',
        label: 'assets',
        leading: Icons.folder,
        children: [
          TreeItem(value: 'assets/cover.jpg', label: 'cover.jpg', leading: Icons.image_outlined),
          TreeItem(value: 'assets/placeholder.png', label: 'placeholder.png', leading: Icons.image_outlined),
        ],
      ),
      TreeItem(
        value: 'lib',
        label: 'lib',
        leading: Icons.folder,
        children: [
          TreeItem(
            value: 'lib/screens',
            label: 'screens',
            leading: Icons.folder,
            children: [
              TreeItem(value: 'lib/screens/album.dart', label: 'album.dart', leading: Icons.code),
              TreeItem(value: 'lib/screens/detail.dart', label: 'detail.dart', leading: Icons.code),
            ],
          ),
          TreeItem(value: 'lib/main.dart', label: 'main.dart', leading: Icons.code),
          TreeItem(value: 'lib/theme.dart', label: 'theme.dart', leading: Icons.palette_outlined),
        ],
      ),
      TreeItem(
        value: 'test',
        label: 'test',
        leading: Icons.folder,
        children: [TreeItem(value: 'test/album_test.dart', label: 'album_test.dart', leading: Icons.code)],
      ),
      TreeItem(value: 'build', label: 'build（只读）', leading: Icons.lock_outline, disabled: true),
      TreeItem(value: 'pubspec.yaml', label: 'pubspec.yaml', leading: Icons.tune),
      TreeItem(value: 'README.md', label: 'README.md', leading: Icons.description_outlined),
    ],
  );

  @override
  void dispose() {
    _project.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '相册项目文件',
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: Div(
                style: const Style(fontWeight: .w600, maxLines: 1, textOverflow: .ellipsis),
                child: 'photo_journal',
              ),
            ),
            AndroidIconButton(icon: Icons.unfold_more, tooltip: '展开全部', onTap: (_) => _project.expandAll()),
            AndroidIconButton(icon: Icons.unfold_less, tooltip: '收起全部', onTap: (_) => _project.collapseAll()),
          ],
        ),
        const AndroidDivider(),
        AndroidTree(controller: _project),
        const AndroidDivider(),
        // 选择变更只更新路径和新旧行，不重新构造整棵树。
        ListenableBuilder(
          listenable: _project,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              spacing: 12,
              children: [
                Div(style: const Style(opacity: .68), child: '已选'),
                Expanded(
                  child: Div(
                    style: Style(color: Div.of(context).primary, fontWeight: .w500),
                    child: _project.selectedKey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
