import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupMenu, PopupMenuItemsBuilder;

import '../../commons/shadow.dart';
import '../../theme.dart';
import '../basic/card.dart';
import '../data/list_tile.dart';
import '../data/menu.dart';
import '../data/menu_item.dart' show M2MenuInk;
import '../overlays/transitions.dart';

/// Material 2 弹出菜单，复用基础 PopupMenu 的定位、过渡、关闭及焦点恢复。
class const M2PopupMenu({
  super.key,
  final GlobalKey<PopupState>? popupKey,
  final PopupPlacement placement = .bottom,
  final bool overlapTarget = false,
  final EdgeInsets viewportPadding = const EdgeInsets.all(8),
  final double spacing = 4,
  final Set<PopupTrigger> triggers = const {.click},
  final ValueChanged<bool>? onOpenChanged,

  /// 默认锚定缩放并淡入内容。传 null 可立即进入或退出面板。
  final PopupTransition? transition = MaterialMenuTransitions.popupMenu,

  /// 自定义外壳，覆盖默认卡片。数据菜单默认直接使用 M2Menu 的面板，不叠加第二层阴影。
  final Widget Function(BuildContext context, Widget child)? popupBuilder,

  /// 自定义内容优先于 menus/getMenus，由内容自行决定关闭时机。
  /// 默认包在 8 海拔卡片中，内部 M2ListTile 最小高度 48，副标题和大字可以撑高。
  final WidgetBuilder? builder,

  /// 自定义数据菜单，仍由基础组件进行动态取数和空列表门禁。
  final PopupMenuItemsBuilder? menuBuilder,

  /// 数据菜单使用 M2Menu，叶子命令执行后自动关闭。
  final List<MenuItem>? menus,
  final ValueGetter<List<MenuItem>>? getMenus,
  final MenuStyle? style,
  final M2MenuThemeData? themeData,
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(
    context,
    (context) => PopupMenu(
      popupKey: popupKey,
      placement: placement,
      overlapTarget: overlapTarget,
      viewportPadding: viewportPadding,
      spacing: spacing,
      triggers: triggers,
      onOpenChanged: onOpenChanged,
      transition: transition,
      popupBuilder: popupBuilder ?? (builder == null ? null : _card),
      builder: builder == null
          ? null
          : (context) => Div(
              style: .new(vars: {M2ListTile: Div.of(context).menuTileStyle}),
              child: Builder(builder: builder!),
            ),
      menus: menus,
      getMenus: getMenus,
      menuBuilder:
          menuBuilder ??
          (context, items) => M2Menu.popup(
            context,
            items: items,
            style: style,
            themeData: themeData,
            hoverIntent: hoverIntent,
            viewportPadding: viewportPadding,
          ),
      child: child,
    ),
  );

  /// 外壳跟随整体缩放，内容淡入由基础 PopupMenu 单独处理。
  static Widget _card(BuildContext context, Widget child) => IntrinsicWidth(
    child: M2Card(
      style: .new(
        bgColor: M2MenuInk.elevatedSurface(Div.of(context)),
        boxShadow: M2Shadow.menu,
        borderRadius: .circular(4),
        padding: const .symmetric(vertical: 8),
      ),
      child: child,
    ),
  );
}
