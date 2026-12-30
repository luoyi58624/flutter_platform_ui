import 'package:android_ui/src/core.dart' show IconData, PlatformIcons;
import 'package:material_ui/material_ui.dart' show Icons;

part 'm2.dart';
part 'm3.dart';

/// Material 导航与操作图标。宿主应用需启用 `uses-material-design: true`。
class AndroidPlatformIcons extends PlatformIcons {
  const AndroidPlatformIcons();

  @override
  IconData get back => Icons.arrow_back;

  @override
  IconData get forward => Icons.navigate_next;

  @override
  IconData get close => Icons.close;

  @override
  IconData get menu => Icons.menu;

  @override
  IconData get more => Icons.more_vert;

  @override
  IconData get search => Icons.search;

  @override
  IconData get add => Icons.add;

  @override
  IconData get check => Icons.check;

  @override
  IconData get remove => Icons.remove;

  // chevron_right 自带方向镜像，组件只旋转展开角度，不再额外水平翻转。
  @override
  IconData get treeExpand => Icons.chevron_right;

  @override
  IconData get tableExpand => Icons.chevron_right;

  @override
  IconData get submenu => Icons.chevron_right;

  @override
  IconData get sortAscending => Icons.arrow_upward;

  @override
  IconData get sortDescending => Icons.arrow_downward;

  @override
  IconData get expand => Icons.expand_more;

  @override
  IconData get collapse => Icons.expand_less;
}
