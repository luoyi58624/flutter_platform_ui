import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupMenuState, ContextMenuState;

import '../../../commons/shadow.dart';
import '../../data/list_tile/index.dart';
import '../../data/menu_item/index.dart' show AndroidMenuElevation;
import '../../overlays/transitions.dart';

/// 指针菜单的过渡由当前输入设备决定。
class AndroidContextMenuState extends ContextMenuState {
  @override
  PopupTransition get defaultTransition => AndroidMenuTransitions.contextMenu;
}

/// 命令菜单自行绘制面板。仅给自定义内容提供卡片外壳和列表行默认值。
class AndroidPopupMenuState extends PopupMenuState {
  @override
  PopupTransition get defaultTransition => AndroidMenuTransitions.popupMenu;

  @override
  Widget Function(BuildContext, Widget)? get popupBuilder =>
      widget.popupBuilder ?? (widget.builder == null ? null : _card);

  /// 外壳跟随整体缩放，内容的淡入仍由 Popup 负责。
  static Widget _card(BuildContext context, Widget child) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    return IntrinsicWidth(
      child: Card(
        style: .new(
          bgColor: m3 ? vars.surfaceContainer : vars.elevatedMenuSurface,
          boxShadow: m3 ? AndroidShadow.button : AndroidShadow.menu,
          borderRadius: .circular(4),
          padding: const .symmetric(vertical: 8),
        ),
        child: child,
      ),
    );
  }

  @override
  WidgetBuilder? get builder {
    final content = widget.builder;
    return content == null
        ? null
        : (context) => Div(
            style: .new(vars: {Tokens.listTile: Div.of(context).menuTileStyle}),
            child: Builder(builder: content),
          );
  }
}
