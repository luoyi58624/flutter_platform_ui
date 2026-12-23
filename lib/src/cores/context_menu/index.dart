import '../../components/index.dart' show ElComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart' show ElView, ElStyle;
import '../menu/index.dart' show ElMenu, ElMenuItem, ElMenuStyle;
import '../popup/hover_intent.dart' show ElHoverIntent;
import '../popup/index.dart' show ElPopup, ElPopupState, ElPopupTrigger;
import '../popup/transition/index.dart' show ElPopupTransition;

/// 跟随指针位置打开的菜单，默认响应鼠标右键、触屏或触控笔长按。
class const ElContextMenu({
  super.key,

  /// 通过此键调用 open(position: ...) 或 close()。
  final GlobalKey<ElPopupState>? popupKey,

  /// 相对指针的偏移。水平和垂直方向独立翻转，正值沿展开方向移动，负值反向。
  final Offset offset = Offset.zero,

  /// 菜单与可用视口四边的最小间距。
  final EdgeInsets viewportPadding = EdgeInsets.zero,

  /// 覆盖默认触发方式。传空集合时只响应手动打开。
  final Set<ElPopupTrigger>? triggers,

  /// 覆盖当前平台的过渡。
  final ElPopupTransition? transition,

  /// 面板实际打开或关闭时通知，换坐标不重复通知。
  final ValueChanged<bool>? onOpenChanged,

  /// 包裹内容的外壳，例如卡片。外壳不参与内容过渡。
  final TransitionBuilder? popupBuilder,

  /// 自定义面板内容，优先于 [menus]。可通过 [ElPopup.of] 关闭面板。
  final WidgetBuilder? builder,

  /// 按显示顺序排列的菜单项。没有自定义 [builder] 时，空列表不打开菜单。
  final List<ElMenuItem>? menus,

  /// 逐字段覆盖当前平台的菜单面板样式。
  final ElMenuStyle? style,

  /// 仅控制各层子菜单的悬停展开，不改变根菜单的右键或长按触发方式。
  final ElHoverIntent hoverIntent = ElMenu.defaultHoverIntent,

  /// 接收触发事件的区域。
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final components = ElComponentProvider.of(context);
    return ElPopup.pointer(
      key: popupKey,
      offset: offset,
      viewportPadding: viewportPadding,
      preventBack: true,
      triggers: triggers ?? const {.rightClick, .longPress},
      onOpening: (_) => builder != null || menus?.isNotEmpty == true,
      onOpenChanged: onOpenChanged,
      transition: transition ?? components.contextMenuTransitionBuilder?.call(context),
      popupBuilder: popupBuilder,
      builder: builder ?? _buildMenu,
      child: child,
    );
  }

  Widget _buildMenu(BuildContext context) {
    final items = menus;
    if (items == null || items.isEmpty) return const ElView(style: ElStyle(width: 0, height: 0));
    return ElMenu(
      items: items,
      hoverIntent: hoverIntent,
      viewportPadding: viewportPadding,
      style:
          ElComponentProvider.of(context).menuStyleBuilder?.call(context).merge(style) ?? style ?? const ElMenuStyle(),
      onClose: ElPopup.of(context).close,
    );
  }
}
