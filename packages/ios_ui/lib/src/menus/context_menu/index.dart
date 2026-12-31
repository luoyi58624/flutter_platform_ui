import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../menu/index.dart';

/// 上下文菜单命令。叶子项执行 onPressed 后自动关闭，带 children 的项进入子菜单。
class IosContextMenuAction extends IosMenuItem {
  /// 标题、图标和命令均由基础菜单排版、测量和激活。
  const IosContextMenuAction({
    required super.child,
    super.onPressed,
    super.disabled,
    super.leading,
    super.trailing,
    super.autofocus,
    super.style,
    List<IosContextMenuAction> children = const [],
    super.isDestructiveAction,
    super.selected,
    super.shortcut,
  }) : super(children: children);

  /// 不可选择的分组分隔线。
  const IosContextMenuAction.divider() : super.divider();

  /// 不可选择的分组标题。
  const IosContextMenuAction.group(super.title) : super.group();
}

/// 长按内容或用鼠标右键打开的浮动菜单，普通轻点仍由子组件处理。
///
/// 复用 [ContextMenu] 的指针定位、越界翻转、触摸滑选和键盘导航。
class IosContextMenu extends ContextMenu {
  /// actions 为空时不打开菜单。可通过 popupKey 主动控制开关。
  const IosContextMenu({
    super.key,
    required super.child,
    required List<IosContextMenuAction> actions,
    super.popupKey,
    super.onOpenChanged,
    super.offset,
    super.viewportPadding = const .all(8),
    super.triggers,
    super.style,
  }) : super(menus: actions, transition: const .connected());

  @override
  Widget buildMenu(BuildContext context, List<MenuItem> items) =>
      IosMenuPanel.build(context, items, viewportPadding: viewportPadding, style: style);
}
