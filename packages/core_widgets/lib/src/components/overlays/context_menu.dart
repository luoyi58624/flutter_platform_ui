import 'package:core_widgets/cores.dart';

import 'popup_menu.dart' show MenuTransition;

import '../app/index.dart' show Components;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' hide Animation;

/// 跟随指针位置打开的菜单，默认响应鼠标右键、触屏或触控笔长按。
class const ContextMenu({
  super.key,

  /// 通过此键调用 open(position: ...) 或 close()。
  final GlobalKey<PopupState>? popupKey,

  /// 相对指针的偏移。水平和垂直方向独立翻转，正值沿展开方向移动，负值反向。
  final Offset offset = Offset.zero,

  /// 菜单与可用视口四边的最小间距。
  final EdgeInsets? viewportPadding,

  /// 覆盖默认触发方式。传空集合时只响应手动打开。
  final Set<PopupTrigger>? triggers,

  /// 当前菜单的过渡。
  final PopupTransition? transition = const MenuTransition(),

  /// 面板实际打开或关闭时通知，换坐标不重复通知。
  final ValueChanged<bool>? onOpenChanged,

  /// 包裹内容的外壳，例如卡片。外壳不参与内容过渡。
  final TransitionBuilder? popupBuilder,

  /// 自定义面板内容，优先于 [menus] 和 [getMenus]。可通过 [Popup.of] 关闭面板。
  final WidgetBuilder? builder,

  /// 按显示顺序排列的菜单项。没有自定义 [builder] 时，空列表不打开菜单。
  final List<MenuItem>? menus,

  /// 按需读取当前菜单项，优先于 [menus]，适用于右键命中后才能确定命令的场景。
  /// 打开前和构建面板时都会读取，应无副作用。返回空列表时不打开菜单。
  final ValueGetter<List<MenuItem>>? getMenus,

  /// 传给此实例使用的面板样式。
  final MenuStyle? style,

  /// 各层子菜单的悬停展开和失焦收起延迟，见 [Menu.hoverIntent]。不改变根菜单的触发方式。
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,

  /// 接收触发事件的区域。
  required final Widget child,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  ContextMenuState createState() => Components.instance.createContextMenuState();
}

/// 指针、键盘打开同一个 Popup。动态命令先做空列表检查，在面板内再读取本次内容。
class ContextMenuState extends State<ContextMenu> {
  @protected
  GlobalKey<PopupState>? get popupKey => widget.popupKey;

  @protected
  EdgeInsets get viewportPadding => widget.viewportPadding ?? .zero;

  @protected
  PopupTransition? get defaultTransition => null;

  @protected
  TransitionBuilder? get popupBuilder => widget.popupBuilder;

  /// 在确定有可用内容后通知平台本次打开，空列表仍允许事件交给外层。
  @protected
  void onOpening() {}

  @override
  Widget build(BuildContext context) {
    // 退场中的浮层只读打开时绑定的命令源，不能读取下一次点击的新菜单。
    final source = widget;
    final padding = viewportPadding;
    List<MenuItem> items() => source.getMenus?.call() ?? source.menus ?? const [];
    return Popup.pointer(
      key: popupKey,
      offset: source.offset,
      viewportPadding: padding,
      preventBack: true,
      triggers: source.triggers ?? const {.rightClick, .longPress},
      onOpening: (_) {
        if (source.builder == null && items().isEmpty) return false;
        onOpening();
        return true;
      },
      onOpenChanged: source.onOpenChanged,
      transition: source.transition is MenuTransition ? defaultTransition : source.transition,
      popupBuilder: popupBuilder,
      builder:
          source.builder ??
          (context) => Menu.popup(
            context,
            items: items(),
            style: source.style,
            hoverIntent: source.hoverIntent,
            viewportPadding: padding,
          ),
      child: source.child,
    );
  }
}
