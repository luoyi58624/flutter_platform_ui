import 'package:core_widgets/cores.dart';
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
  final EdgeInsets viewportPadding = EdgeInsets.zero,

  /// 覆盖默认触发方式。传空集合时只响应手动打开。
  final Set<PopupTrigger>? triggers,

  /// 当前菜单的过渡。
  final PopupTransition? transition,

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

  /// 触屏子菜单返回标记。
  final Object? backIcon,

  /// 指定 [Menu.desktop] 的交互模式。默认按平台选择；狭窄窗口可传 false 使用原位返回。
  final bool? desktop,

  /// 菜单行装饰和局部样式，由调用方提供。
  final MenuItemBuilder? itemBuilder,
  final MenuItemStyleBuilder? itemStyleBuilder,

  /// 当前层的单字符助记键解析规则，参见 [Menu.accessKey]。自定义 [builder] 不受影响。
  final String? Function(MenuItem)? accessKey,

  /// 各层子菜单的悬停展开和失焦收起延迟，见 [Menu.hoverIntent]。不改变根菜单的触发方式。
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,

  /// 接收触发事件的区域。
  required final Widget child,
}) extends StatelessWidget {
  List<MenuItem> get _items => getMenus?.call() ?? menus ?? const [];

  @override
  Widget build(BuildContext context) {
    return Popup.pointer(
      key: popupKey,
      offset: offset,
      viewportPadding: viewportPadding,
      preventBack: true,
      triggers: triggers ?? const {.rightClick, .longPress},
      onOpening: (_) => builder != null || _items.isNotEmpty,
      onOpenChanged: onOpenChanged,
      transition: transition,
      popupBuilder: popupBuilder,
      builder: builder ?? (context) => buildMenu(context, _items),
      child: child,
    );
  }

  /// 菜单数据已经过空列表检查，品牌只需提供面板样式和行装饰。
  @protected
  Widget buildMenu(BuildContext context, List<MenuItem> items) => Menu.popup(
    context,
    items: items,
    backIcon: backIcon,
    desktop: desktop,
    itemBuilder: itemBuilder,
    itemStyleBuilder: itemStyleBuilder,
    accessKey: accessKey,
    style: style,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );
}
