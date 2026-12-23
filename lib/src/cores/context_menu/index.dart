import 'package:flutter/animation.dart' show Animation;

import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, Style, Transform;
import '../menu/index.dart' show Menu, MenuItem, MenuStyle;
import '../popup/index.dart' show HoverIntent, Popup, PopupState, PopupTransition, PopupTrigger;

/// 解析右键菜单的弹出过渡；返回 null 时不应用动画。
typedef ContextMenuTransitionBuilder = PopupTransition? Function(BuildContext context);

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

  /// 覆盖组件预设和 [defaultTransitionBuilder] 的过渡。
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

  /// 逐字段覆盖当前平台的菜单面板样式。
  final MenuStyle? style,

  /// 各层子菜单的悬停展开和失焦收起延迟，见 [Menu.hoverIntent]。不改变根菜单的触发方式。
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,

  /// 接收触发事件的区域。
  required final Widget child,
}) extends StatelessWidget {
  /// 默认从指针落点缩放淡入，桌面端立即关闭，移动端淡出。设为 null 可关闭默认动画。
  ///
  /// 建议在 runApp 前配置。单个菜单的 [transition] 和组件预设可覆盖此值。
  static ContextMenuTransitionBuilder? defaultTransitionBuilder = (context) => ComponentProvider.of(context).isDesktop
      ? const _DesktopContextMenuTransition()
      : const _MobileContextMenuTransition();

  /// 面板在屏幕边缘翻转后，仍从靠近指针的角展开。
  static Widget _frame(BuildContext context, Widget child, {required double scale, required double opacity}) => Div(
    style: Style(
      opacity: opacity,
      transform: Transform.scale(scale),
      transformOrigin:
          Popup.watch(context)?.geometry?.origin ?? AlignmentDirectional.topStart.resolve(Directionality.of(context)),
    ),
    child: child,
  );

  List<MenuItem>? get _items => getMenus?.call() ?? menus;

  @override
  Widget build(BuildContext context) {
    final components = ComponentProvider.of(context);
    return Popup.pointer(
      key: popupKey,
      offset: offset,
      viewportPadding: viewportPadding,
      preventBack: true,
      triggers: triggers ?? const {.rightClick, .longPress},
      onOpening: (_) => builder != null || _items?.isNotEmpty == true,
      onOpenChanged: onOpenChanged,
      transition: transition ?? components.contextMenuTransitionBuilder?.call(context),
      popupBuilder: popupBuilder,
      builder: builder ?? _buildMenu,
      child: child,
    );
  }

  Widget _buildMenu(BuildContext context) {
    final items = _items;
    if (items == null || items.isEmpty) {
      return const Div(style: Style(width: 0, height: 0));
    }
    return Menu(
      items: items,
      hoverIntent: hoverIntent,
      viewportPadding: viewportPadding,
      style: ComponentProvider.of(context).menuStyleBuilder?.call(context).merge(style) ?? style ?? const MenuStyle(),
      onClose: Popup.of(context).close,
    );
  }
}

/// 桌面端轻微放大并淡入，关闭时立即移除面板。
class _DesktopContextMenuTransition extends PopupTransition {
  const _DesktopContextMenuTransition()
    : super(duration: const Duration(milliseconds: 130), reverseDuration: Duration.zero);

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    final progress = Curves.easeOut.transform(animation.value);
    return ContextMenu._frame(context, child, scale: .97 + .03 * progress, opacity: progress);
  }
}

/// 移动端 190ms 完成淡入，260ms 完成缩放；退场只淡出。
class _MobileContextMenuTransition extends PopupTransition {
  const _MobileContextMenuTransition()
    : super(duration: const Duration(milliseconds: 260), reverseDuration: const Duration(milliseconds: 200));

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) =>
      _MobileContextMenuFrame(animation, child);
}

class _MobileContextMenuFrame extends StatefulWidget {
  const _MobileContextMenuFrame(this.animation, this.child);

  final Animation<double> animation;
  final Widget child;

  @override
  State<_MobileContextMenuFrame> createState() => _MobileContextMenuFrameState();
}

class _MobileContextMenuFrameState extends State<_MobileContextMenuFrame> {
  static const _scale = Cubic(.18, .79, .22, 1);
  static const _opacity = Interval(0, 190 / 260, curve: Curves.ease);

  // 每个面板保留最后一帧进场进度，中途关闭时保持当前尺寸。
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    final animation = widget.animation;
    if (animation.isForwardOrCompleted) _progress = animation.value;
    final fade = _progress == 0 ? 0.0 : Curves.ease.transform((animation.value / _progress).clamp(0.0, 1.0));
    return ContextMenu._frame(
      context,
      widget.child,
      scale: _scale.transform(_progress),
      opacity: _opacity.transform(_progress) * fade,
    );
  }
}
