import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:material2_ui/src/core.dart';

import '../../theme.dart';
import '../basic/icon.dart';
import '../data/menu.dart';
import '../data/menu_item.dart';
import 'menu_style.dart';
import 'transitions.dart';

/// 指针位置弹出的 Material 菜单，触发、嵌套命令和焦点由基础 [ContextMenu] 处理。
///
/// 默认右击或长按打开。传入 [menus] 或 [getMenus] 显示与 [M2Menu] 一致的命令面板；
/// 完全自定义时传入 [builder]，在内容中使用 Popup.of(context).close() 关闭。
class const M2ContextMenu({
  super.key,
  final GlobalKey<PopupState>? popupKey,
  final Offset offset = Offset.zero,
  final EdgeInsets viewportPadding = EdgeInsets.zero,

  /// 空集合禁用自动触发，仍可通过 [popupKey] 打开菜单。
  final Set<PopupTrigger>? triggers,
  final ValueChanged<bool>? onOpenChanged,

  /// 面板和外壳分别构建，外壳不参与内容淡入。
  final TransitionBuilder? popupBuilder,
  final WidgetBuilder? builder,
  final List<MenuItem>? menus,

  /// 每次打开时按需读取，优先于 [menus]；空列表不会弹出空面板。
  final ValueGetter<List<MenuItem>>? getMenus,
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,
  final MenuItemBuilder? itemBuilder,
  final MenuItemStyleBuilder? itemStyleBuilder,
  final Object? backIcon,

  /// 仅切换到紧凑平台外观。桌面保留原生高亮，触屏保持滑选时的逐行按压反馈。
  /// 定位、快捷键、触发和关闭策略与默认的 Material 外观相同。
  final bool usePlatformStyle = false,

  /// 只覆盖 Material 面板的主题，不影响显式平台外观或自定义内容。
  final M2MenuThemeData? themeData,

  /// 逐字段覆盖当前外观，不替换其余面板和命令行预设。
  final MenuStyle? style,
  final PopupTransition? transition,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      usePlatformStyle || builder != null ? _buildTarget(context) : M2Theme.withDefaults(context, _buildTarget);

  /// 只注入面板配色、图标和行装饰，动态取数、空列表门禁与指针焦点仍由 ContextMenu 管理。
  Widget _buildTarget(BuildContext context) {
    final material = !usePlatformStyle && builder == null;
    return ContextMenu(
      popupKey: popupKey,
      offset: offset,
      viewportPadding: viewportPadding,
      triggers: triggers,
      onOpenChanged: onOpenChanged,
      popupBuilder: popupBuilder,
      builder: builder,
      menus: menus,
      getMenus: getMenus,
      hoverIntent: hoverIntent,
      itemBuilder: itemBuilder ?? (material ? M2MenuItem.decorate : null),
      itemStyleBuilder: itemStyleBuilder ?? (material ? M2MenuItem.styleFor : MaterialMenuStyle.itemStyle),
      backIcon: backIcon ?? M2PlatformIcons.resolve(context)?.back,
      style: material ? M2Menu.styleFor(context, style: style, themeData: themeData) : MaterialMenuStyle.resolve(style),
      transition: transition ?? MaterialMenuTransitions.contextMenu,
      child: child,
    );
  }
}
