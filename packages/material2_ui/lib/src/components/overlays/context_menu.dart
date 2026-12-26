import 'package:core_widgets/base_widgets.dart' as base show ContextMenu, PopupMenu;
import 'package:core_widgets/cores.dart' show ComponentProvider, Div, MenuItemStyleBuilder, PopupTransition;
import 'package:core_widgets/flutter_widgets.dart' show BuildContext, StatelessWidget, Widget;
import 'package:core_widgets/style.dart' show MenuStyle;

import 'menu_style.dart';
import 'transitions.dart';

/// 等到触屏子菜单展示时再读取所在子树的图标预设。
class _BackIcon extends StatelessWidget {
  const _BackIcon();

  @override
  Widget build(BuildContext context) => Div(child: ComponentProvider.of(context).icons?.back);
}

/// 右键触发、嵌套菜单和焦点由 Base 持有，样式与过渡由此入口组装。
class ContextMenu extends base.ContextMenu {
  ContextMenu({
    super.key,
    super.popupKey,
    super.offset,
    super.viewportPadding,
    super.triggers,
    super.onOpenChanged,
    super.popupBuilder,
    super.builder,
    super.menus,
    super.getMenus,
    super.hoverIntent,
    super.itemBuilder,
    MenuItemStyleBuilder? itemStyleBuilder,
    Object? backIcon,
    MenuStyle? style,
    PopupTransition? transition,
    required super.child,
  }) : super(
         itemStyleBuilder: itemStyleBuilder ?? MaterialMenuStyle.itemStyle,
         backIcon: backIcon ?? const _BackIcon(),
         style: MaterialMenuStyle.resolve(style),
         transition: transition ?? MaterialMenuTransitions.contextMenu,
       );
}

/// 通过实例向锚定菜单传递 Material 2 外观。
class PopupMenu extends base.PopupMenu {
  PopupMenu({
    super.key,
    super.popupKey,
    super.placement,
    super.overlapTarget,
    super.viewportPadding,
    super.spacing,
    super.triggers,
    super.onOpenChanged,
    super.popupBuilder,
    super.builder,
    super.menuBuilder,
    Object? backIcon,
    MenuItemStyleBuilder? itemStyleBuilder,
    super.menus,
    super.getMenus,
    super.hoverIntent,
    MenuStyle? style,
    PopupTransition? transition,
    required super.child,
  }) : super(
         style: MaterialMenuStyle.resolve(style),
         backIcon: backIcon ?? const _BackIcon(),
         itemStyleBuilder: itemStyleBuilder ?? MaterialMenuStyle.itemStyle,
         transition: transition ?? MaterialMenuTransitions.popupMenu,
       );
}
