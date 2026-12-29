import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupMenu, PopupMenuItemsBuilder;

import '../../commons/shadow.dart';
import '../basic/card.dart';
import '../data/list_tile.dart';
import '../data/menu.dart';
import '../data/menu_item.dart' show M2MenuInk;
import '../overlays/transitions.dart';

/// Material 2 弹出菜单，复用基础 PopupMenu 的定位、过渡、关闭及焦点恢复。
class M2PopupMenu extends PopupMenu {
  const M2PopupMenu({
    super.key,
    super.popupKey,
    super.placement,
    super.overlapTarget,
    super.viewportPadding,
    super.spacing,
    super.triggers,
    super.onOpenChanged,
    super.transition = MaterialMenuTransitions.popupMenu,
    super.popupBuilder,
    super.builder,
    super.menuBuilder,
    super.menus,
    super.getMenus,
    super.style,
    super.hoverIntent,
    required super.child,
  });

  /// 数据菜单已经有面板，仅为自定义内容补充卡片和列表行样式。
  @override
  Widget Function(BuildContext, Widget)? get popupBuilder =>
      super.popupBuilder ?? (super.builder == null ? null : _card);

  @override
  WidgetBuilder? get builder {
    final content = super.builder;
    return content == null
        ? null
        : (context) => Div(
            style: .new(vars: {Tokens.listTile: Div.of(context).menuTileStyle}),
            child: Builder(builder: content),
          );
  }

  @override
  PopupMenuItemsBuilder get menuBuilder =>
      super.menuBuilder ??
      (context, items) =>
          M2Menu.popup(context, items: items, style: style, hoverIntent: hoverIntent, viewportPadding: viewportPadding);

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
