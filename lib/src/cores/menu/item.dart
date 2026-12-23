import '../../official_widgets.dart' show IconData, VoidCallback, Widget, immutable;

import 'shortcut.dart';
import 'style.dart';

/// 命令菜单项，可以执行命令、展开子菜单或显示分割线。
@immutable
class MenuItem {
  const MenuItem({
    this.title,
    this.leading,
    this.shortcut,
    this.trailing,
    this.disabled = false,
    this.autofocus = false,
    this.onPressed,
    this.children = const [],
    this.submenuStyle,
  }) : _divider = false;

  /// 创建分割线
  const MenuItem.divider()
    : _divider = true,
      title = null,
      leading = null,
      shortcut = null,
      trailing = null,
      disabled = false,
      autofocus = false,
      onPressed = null,
      submenuStyle = null,
      children = const [];

  /// 是否为分割线
  bool get isDivider => _divider;
  final bool _divider;

  /// 定义菜单标题，默认渲染文本
  final Object? title;

  /// 定义前缀，支持 [IconData]、[Widget]
  final Object? leading;

  /// 叶子命令的快捷键，例如 [Shortcut.copy]。菜单持焦时从当前层向父层匹配，
  /// 同层按列表顺序取首个匹配项。禁用项不执行，也不向外传递该组合键。
  /// 命中可用项时与点击一样请求关闭菜单，即使未设置 [onPressed]。不会注册全局快捷键。
  final Shortcut? shortcut;

  /// 菜单末尾的图标，支持 [IconData] 或 [Widget]。
  /// 未指定且 [children] 非空时显示子菜单箭头。
  final Object? trailing;

  /// 禁用菜单
  final bool disabled;

  /// 菜单请求焦点时，优先聚焦此项。可用于从选择器的当前值开始键盘导航。
  /// 同一面板只应标记一个可用项；禁用项、子菜单以及关闭自动聚焦的菜单会忽略此值。
  final bool autofocus;

  /// 激活叶子项时，在请求关闭菜单前调用。父项只展开子菜单。
  final VoidCallback? onPressed;

  /// 点击、悬停或按右方向键时展开的下一层菜单。
  final List<MenuItem> children;

  /// 仅覆盖此项展开的子菜单样式。未声明的字段沿用父菜单，不影响当前行或同级分支。
  /// 例如 `MenuStyle(style: Style(width: 180))` 只改变子面板宽度。
  final MenuStyle? submenuStyle;
}
