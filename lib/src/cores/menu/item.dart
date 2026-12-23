import 'package:flutter/widgets.dart';

/// 命令菜单项，可以执行命令、展开子菜单或显示分割线。
@immutable
class ElMenuItem {
  const ElMenuItem({
    this.title,
    this.leading,
    this.shortcut,
    this.trailing,
    this.disabled = false,
    this.onPressed,
    this.children = const [],
  }) : _divider = false;

  /// 创建分割线
  const ElMenuItem.divider()
    : _divider = true,
      title = null,
      leading = null,
      shortcut = null,
      trailing = null,
      disabled = false,
      onPressed = null,
      children = const [];

  /// 是否为分割线
  bool get isDivider => _divider;
  final bool _divider;

  /// 定义菜单标题，默认渲染文本
  final Object? title;

  /// 定义前缀，支持 [IconData]、[Widget]
  final Object? leading;

  /// 桌面菜单的快捷键提示，例如 Ctrl+Shift+S。只显示文本，不注册快捷键。
  final String? shortcut;

  /// 桌面菜单末尾的图标，支持 [IconData] 或 [Widget]。
  /// 未指定且 [children] 非空时显示子菜单箭头。
  final Object? trailing;

  /// 禁用菜单
  final bool disabled;

  /// 激活叶子项时，在请求关闭菜单后调用。父项只展开子菜单。
  final VoidCallback? onPressed;

  /// 桌面端悬停、点击或按右方向键时展开的下一层菜单。
  final List<ElMenuItem> children;
}
