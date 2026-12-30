import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupMenu, PopupMenuItemsBuilder;

import '../../../commons/shadow.dart';
import '../../basic/card/index.dart';
import '../../data/list_tile/index.dart';
import '../../data/menu/index.dart';
import '../../data/menu_item/index.dart' show AndroidMenuInk;
import '../../overlays/transitions.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 弹出菜单，复用基础 PopupMenu 的定位、过渡、关闭及焦点恢复。
class AndroidPopupMenu extends PopupMenu {
  const AndroidPopupMenu({
    super.key,
    super.popupKey,
    super.placement,
    super.overlapTarget,
    super.viewportPadding,
    super.spacing,
    super.triggers,
    super.onOpenChanged,
    super.transition = AndroidMenuTransitions.popupMenu,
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
      (context, items) => AndroidMenu.popup(
        context,
        items: items,
        style: style,
        hoverIntent: hoverIntent,
        viewportPadding: viewportPadding,
      );
}
