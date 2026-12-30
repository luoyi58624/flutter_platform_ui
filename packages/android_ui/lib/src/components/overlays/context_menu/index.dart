import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:android_ui/src/core.dart';

import '../../data/menu/index.dart';
import '../../data/menu_item/index.dart';
import '../menu_style.dart';
import '../transitions.dart';

part 'm2.dart';
part 'm3.dart';

/// 指针位置弹出的 Material 菜单，触发、嵌套命令和焦点由基础 [ContextMenu] 处理。
///
/// 默认右击或长按打开。传入 [menus] 或 [getMenus] 显示与 [AndroidMenu] 一致的命令面板；
/// 完全自定义时传入 [builder]，在内容中使用 Popup.of(context).close() 关闭。
class AndroidContextMenu extends ContextMenu {
  const AndroidContextMenu({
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
  PopupTransition get transition => super.transition ?? AndroidMenuTransitions.contextMenu;

  @override
  Widget buildMenu(BuildContext context, List<MenuItem> items) => Menu.popup(
    context,
    items: items,
    itemBuilder: itemBuilder ?? (usePlatformStyle ? null : AndroidMenuItem.decorate),
    itemStyleBuilder: itemStyleBuilder ?? (usePlatformStyle ? AndroidMenuStyle.itemStyle : AndroidMenuItem.styleFor),
    backIcon: backIcon ?? ComponentProvider.of(context).icons.back,
    style: usePlatformStyle ? AndroidMenuStyle.resolve(style) : AndroidMenu.styleFor(context, style: style),
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );
}
