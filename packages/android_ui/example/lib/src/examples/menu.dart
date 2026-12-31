import 'package:flutter/services.dart' show Clipboard;

import '../widgets/demo_imports.dart';

/// 选中文件后，命令菜单和列表共用当前文件与排序方式。
class MenuExample extends StatefulWidget {
  const MenuExample({super.key});

  @override
  State<MenuExample> createState() => _MenuExampleState();
}

class _MenuExampleState extends State<MenuExample> {
  static const _files = [
    (name: '会议纪要', icon: Icons.description_outlined, time: '10:30', kb: 480),
    (name: '项目排期', icon: Icons.grid_on, time: '09:45', kb: 920),
    (name: '旅行照片', icon: Icons.photo_outlined, time: '08:10', kb: 720),
  ];
  String _current = _files.first.name;
  String _sort = '修改时间';
  final _stars = <String>{};

  Future<void> _copyName() async {
    final name = _current;
    try {
      await Clipboard.setData(.new(text: name));
    } catch (_) {
      if (mounted) AndroidMessage.show(context, '复制失败');
      return;
    }
    if (mounted) AndroidMessage.show(context, '已复制：$name');
  }

  @override
  Widget build(BuildContext context) {
    final starred = _stars.contains(_current);
    final commands = AndroidMenu(
      autofocus: false,
      viewportPadding: const .all(8),
      items: [
        const AndroidMenuItem.group(title: '文件操作'),
        AndroidMenuItem(title: '复制名称', leading: Icons.content_copy, shortcut: .copy, onPressed: _copyName),
        AndroidMenuItem(
          title: starred ? '取消收藏' : '收藏',
          leading: starred ? Icons.star : Icons.star_border,
          onPressed: () => setState(() => starred ? _stars.remove(_current) : _stars.add(_current)),
        ),
        const AndroidMenuItem(title: '重命名', leading: Icons.edit_outlined, disabled: true),
        const AndroidMenuItem.divider(),
        AndroidMenuItem(
          title: '排序方式',
          leading: Icons.sort,
          children: [
            for (final sort in ['名称', '修改时间', '大小'])
              AndroidMenuItem(title: sort, selected: _sort == sort, onPressed: () => setState(() => _sort = sort)),
          ],
        ),
      ],
    );
    final ordered = _files.toList()
      ..sort(
        (a, b) => switch (_sort) {
          '名称' => a.name.compareTo(b.name),
          '大小' => b.kb.compareTo(a.kb),
          _ => b.time.compareTo(a.time),
        },
      );
    final files = AndroidCard(
      child: AndroidListGroup(
        children: [
          Padding(
            padding: const .symmetric(horizontal: 16, vertical: 14),
            child: Wrap(
              alignment: .spaceBetween,
              crossAxisAlignment: .center,
              spacing: 12,
              children: [
                const Div(
                  style: .new(fontSize: 14, fontWeight: .w500, lineHeight: 20 / 14),
                  child: '最近文件',
                ),
                Div(
                  style: .new(
                    color: Div.of(context).textColor.withValues(alpha: .70),
                    fontSize: 12,
                    lineHeight: 16 / 12,
                  ),
                  child: '按$_sort排序',
                ),
              ],
            ),
          ),
          for (final file in ordered)
            AndroidListTile(
              key: ValueKey(file.name),
              title: file.name,
              leading: _stars.contains(file.name) ? Icons.star : file.icon,
              subtitle: '今天 ${file.time}',
              trailing: Text('${file.kb} KB', style: .new(direction: .ltr)),
              onTap: (_) => setState(() => _current = file.name),
              selected: _current == file.name,
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 600
          ? Column(crossAxisAlignment: .stretch, spacing: 20, children: [commands, files])
          : Row(
              crossAxisAlignment: .start,
              spacing: 24,
              children: [
                commands,
                Expanded(child: files),
              ],
            ),
    );
  }
}
