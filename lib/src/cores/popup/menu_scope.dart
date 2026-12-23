import 'package:flutter/gestures.dart'
    show GestureBinding, PointerDownEvent, PointerEvent, PointerRoute, PointerScrollEvent, PointerPanZoomStartEvent;

import '../../official_widgets.dart';

/// 同一条菜单链共享外部点击区域、关闭入口和悬停通知。
class MenuScope extends InheritedWidget {
  const MenuScope({
    super.key,
    required this.groupId,
    required this.close,
    required this.branch,
    this.pointerDismiss,
    this.onEnter,
    this.onExit,
    required super.child,
  });

  final Object groupId;
  final VoidCallback close;
  final MenuBranch branch;
  final MenuPointerDismiss? pointerDismiss;
  final VoidCallback? onEnter;
  final ValueChanged<Offset>? onExit;

  static MenuScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MenuScope>();

  @override
  bool updateShouldNotify(MenuScope oldWidget) =>
      groupId != oldWidget.groupId ||
      close != oldWidget.close ||
      branch != oldWidget.branch ||
      pointerDismiss != oldWidget.pointerDismiss ||
      onEnter != oldWidget.onEnter ||
      onExit != oldWidget.onExit;
}

/// 在菜单外按下或滚动时关闭根菜单，子菜单沿用同一个命中记录。
final class MenuPointerDismiss {
  MenuPointerDismiss(this._close, this._focusOutside);

  static MenuPointerDismiss? _active;

  final VoidCallback _close;
  final FocusNode? Function() _focusOutside;
  PointerRoute? _route;
  PointerEvent? _insideEvent;

  static FocusNode? get focusOutside => _active == null ? FocusManager.instance.primaryFocus : _active!._focusOutside();

  bool activate() {
    final previous = _active;
    previous?.deactivate();
    // 每次打开使用新路由，避免右键按下换菜单时，旧路由收到本次用于打开的事件。
    void route(PointerEvent event) => _handlePointer(event);
    _route = route;
    _active = this;
    GestureBinding.instance.pointerRouter.addGlobalRoute(route);
    if (previous != this) previous?._close();
    return identical(_route, route);
  }

  /// 退场时立即停止监听；保留焦点来源，让接续打开的菜单能找回原控件。
  void stopListening() {
    final route = _route;
    if (route == null) return;
    _route = null;
    _insideEvent = null;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(route);
  }

  void deactivate() {
    stopListening();
    if (_active == this) _active = null;
  }

  void markInside(PointerEvent event) {
    if (_route != null) _insideEvent = event.original ?? event;
  }

  void _handlePointer(PointerEvent event) {
    if (event is! PointerDownEvent && event is! PointerScrollEvent && event is! PointerPanZoomStartEvent) return;
    final inside = identical(_insideEvent, event.original ?? event);
    _insideEvent = null;
    if (!inside) _close();
  }
}

/// 同一级只打开一个子菜单，父菜单关闭时子菜单跳过退场立即移除。
class MenuBranch {
  VoidCallback? _closeChild;
  final _dismissals = <VoidCallback>{};

  void activate(VoidCallback close) {
    if (_closeChild == close) return;
    final previous = _closeChild;
    _closeChild = close;
    previous?.call();
  }

  void remove(VoidCallback close) {
    if (_closeChild == close) _closeChild = null;
  }

  /// 子菜单打开后登记立即移除入口，退场中的子菜单仍保留，直到自身销毁。
  void attach(VoidCallback dismiss) => _dismissals.add(dismiss);

  void detach(VoidCallback dismiss) => _dismissals.remove(dismiss);

  /// 父面板关闭时随即退出语义；子菜单浮层若继续退场，会留下失去遍历父节点的整屏语义节点。
  void dismissChildren() {
    _closeChild = null;
    for (final dismiss in _dismissals.toList()) {
      dismiss();
    }
  }
}
