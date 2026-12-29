import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:material2_ui/src/core.dart';

import '../data/menu.dart';
import '../data/menu_item.dart';
import 'menu_style.dart';
import 'transitions.dart';

/// 指针位置弹出的 Material 菜单，触发、嵌套命令和焦点由基础 [ContextMenu] 处理。
///
/// 默认右击或长按打开。传入 [menus] 或 [getMenus] 显示与 [M2Menu] 一致的命令面板；
/// 完全自定义时传入 [builder]，在内容中使用 Popup.of(context).close() 关闭。
class M2ContextMenu extends ContextMenu {
  const M2ContextMenu({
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
    super.itemStyleBuilder,
    super.backIcon,
    super.style,
    super.transition,
    this.usePlatformStyle = false,
    required super.child,
  });

  /// 仅切换命令面板外观；快捷键、触发和关闭策略与默认的 Material 外观相同。
  final bool usePlatformStyle;

  @override
  PopupTransition get transition => super.transition ?? MaterialMenuTransitions.contextMenu;

  @override
  Widget buildMenu(BuildContext context, List<MenuItem> items) => Menu.popup(
    context,
    items: items,
    itemBuilder: itemBuilder ?? (usePlatformStyle ? null : M2MenuItem.decorate),
    itemStyleBuilder: itemStyleBuilder ?? (usePlatformStyle ? MaterialMenuStyle.itemStyle : M2MenuItem.styleFor),
    backIcon: backIcon ?? ComponentProvider.of(context).icons.back,
    style: usePlatformStyle ? MaterialMenuStyle.resolve(style) : M2Menu.styleFor(context, style: style),
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );
}
