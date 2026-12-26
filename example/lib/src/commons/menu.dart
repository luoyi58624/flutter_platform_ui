import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';

Image _icon(String name) => Image('assets/context_menu/$name.png', width: 16, height: 16, fit: BoxFit.contain);

final contextMenus = [
  const MenuItem(
    title: '查看',
    children: [
      MenuItem(title: '大图标'),
      MenuItem(title: '中等图标'),
      MenuItem(title: '小图标'),
    ],
  ),
  const MenuItem(
    title: '排序方式',
    children: [
      MenuItem(title: '名称'),
      MenuItem(title: '大小'),
      MenuItem(title: '项目类型'),
      MenuItem(title: '修改日期'),
    ],
  ),
  const MenuItem(title: '刷新'),
  const MenuItem.divider(),
  const MenuItem(title: '粘贴', disabled: true),
  const MenuItem(title: '粘贴快捷方式', disabled: true),
  const MenuItem(title: '撤销 删除', shortcut: Shortcut.undo),
  MenuItem(title: '在终端中打开', leading: _icon('terminal')),
  MenuItem(title: '使用 Visual Studio 打开', leading: _icon('visual_studio')),
  MenuItem(title: 'Open Git GUI here', leading: _icon('git')),
  MenuItem(title: 'Open Git Bash here', leading: _icon('git')),
  MenuItem(title: 'Open MobaXterm terminal here', leading: _icon('mobaxterm')),
  MenuItem(title: '通过 Code 打开', leading: _icon('vscode')),
  MenuItem(title: 'Open Folder as WebStorm Project', leading: _icon('webstorm')),
  const MenuItem.divider(),
  MenuItem(title: 'NVIDIA 控制面板', leading: _icon('nvidia')),
  const MenuItem.divider(),
  const MenuItem(
    title: '新建',
    children: [
      MenuItem(title: '文件夹'),
      MenuItem(title: '快捷方式'),
      MenuItem(title: '文本文档'),
    ],
  ),
  const MenuItem.divider(),
  MenuItem(title: '显示设置', leading: _icon('display')),
  MenuItem(title: '个性化', leading: _icon('personalize')),
];
