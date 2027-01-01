import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';

import '../../../styles/menu.dart';
import '../../../styles/style/style.dart';

/// 命令菜单项，可以执行命令、展开子菜单或显示分割线。
@immutable
class const MenuItem({
  /// 定义菜单标题，默认渲染文本
  final Object? title,

  /// 定义前缀，支持 [IconData]、[Widget]
  final Object? leading,

  /// 叶子命令的快捷键，例如 [Shortcut.copy]。菜单持焦时从当前层向父层匹配，
  /// 同层按列表顺序取首个匹配项。禁用项不执行，也不向外传递该组合键。
  /// 命中可用项时与点击一样请求关闭菜单，即使未设置 [onPressed]。不会注册全局快捷键。
  final Shortcut? shortcut,

  /// 菜单末尾的图标，支持 [IconData] 或 [Widget]。
  /// 未指定且 [children] 非空时显示子菜单箭头。
  final Object? trailing,

  /// 禁用菜单
  final bool disabled = false,
  final bool? _selected,

  /// 本行、分组标题或分隔线的实例样式，最后覆盖菜单共享样式。
  final Style? style,

  /// 菜单请求焦点时，优先聚焦此项。可用于从选择器的当前值开始键盘导航。
  /// 同一面板只应标记一个可用项；禁用项、子菜单以及关闭自动聚焦的菜单会忽略此值。
  final bool autofocus = false,

  /// 激活叶子项时，在请求关闭菜单前调用。父项只展开子菜单。
  final VoidCallback? onPressed,

  /// 点击、悬停或按右方向键时展开的下一层菜单。
  final List<MenuItem> children = const [],

  /// 仅覆盖此项展开的子菜单样式。未声明的字段沿用父菜单，不影响当前行或同级分支。
  /// 例如 `MenuStyle(style: Style(width: 180))` 只改变子面板宽度。
  final MenuStyle? submenuStyle,
}) {
  /// 分隔线与分组标题均不参与键盘导航、快捷键及滑选。
  const factory MenuItem.divider({Style? style}) = _Divider;

  /// 创建只读分组标题。
  const factory MenuItem.group({required Object? title, Style? style}) = _Group;

  /// 是否为分隔线。
  bool get isDivider => this is _Divider;

  /// 是否为只读分组标题。
  bool get isGroup => this is _Group;

  /// 业务选中状态，与子菜单是否展开相互独立。省略时为 false，且不占勾选位置。
  bool get selected => _selected ?? false;

  /// 仅显式传布尔值的叶子行参与勾选；保留已有前缀标记和自定义后缀的优先级。
  bool showsCheck(MenuStyle style) =>
      _selected != null &&
      style.checkIndicator != null &&
      style.selectedIcon == null &&
      style.trailingPolicy != .hidden &&
      trailing == null &&
      children.isEmpty;
}

class const _Divider({super.style}) extends MenuItem;
class const _Group({required super.title, super.style}) extends MenuItem;
