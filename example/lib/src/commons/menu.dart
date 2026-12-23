import 'package:base_ui/base_ui.dart';

ElImageView _icon(String name) => ElImageView(
  'assets/context_menu/$name.png',
  width: 16,
  height: 16,
  fit: BoxFit.contain,
);

final contextMenus = [
  const ElMenuItem(
    title: '查看',
    children: [
      ElMenuItem(title: '大图标'),
      ElMenuItem(title: '中等图标'),
      ElMenuItem(title: '小图标'),
    ],
  ),
  const ElMenuItem(
    title: '排序方式',
    children: [
      ElMenuItem(title: '名称'),
      ElMenuItem(title: '大小'),
      ElMenuItem(title: '项目类型'),
      ElMenuItem(title: '修改日期'),
    ],
  ),
  const ElMenuItem(title: '刷新'),
  const ElMenuItem.divider(),
  const ElMenuItem(title: '粘贴', disabled: true),
  const ElMenuItem(title: '粘贴快捷方式', disabled: true),
  const ElMenuItem(title: '撤销 删除', shortcut: 'Ctrl+Z'),
  ElMenuItem(title: '在终端中打开', leading: _icon('terminal')),
  ElMenuItem(title: '使用 Visual Studio 打开', leading: _icon('visual_studio')),
  ElMenuItem(title: 'Open Git GUI here', leading: _icon('git')),
  ElMenuItem(title: 'Open Git Bash here', leading: _icon('git')),
  ElMenuItem(
    title: 'Open MobaXterm terminal here',
    leading: _icon('mobaxterm'),
  ),
  ElMenuItem(title: '通过 Code 打开', leading: _icon('vscode')),
  ElMenuItem(
    title: 'Open Folder as WebStorm Project',
    leading: _icon('webstorm'),
  ),
  const ElMenuItem.divider(),
  ElMenuItem(title: 'NVIDIA 控制面板', leading: _icon('nvidia')),
  const ElMenuItem.divider(),
  const ElMenuItem(
    title: '新建',
    children: [
      ElMenuItem(title: '文件夹'),
      ElMenuItem(title: '快捷方式'),
      ElMenuItem(title: '文本文档'),
    ],
  ),
  const ElMenuItem.divider(),
  ElMenuItem(title: '显示设置', leading: _icon('display')),
  ElMenuItem(title: '个性化', leading: _icon('personalize')),
];
