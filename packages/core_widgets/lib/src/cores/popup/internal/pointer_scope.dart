part of '../popup.dart';

/// 沿现有弹窗树解析指针作用域，无需额外的 InheritedWidget 或子层注册表。
extension _PointerPopupScope on PopupState {
  /// 最近的指针祖先决定同级互斥范围，普通元素弹窗不划分新组。
  PopupState? get _pointerParent {
    for (var parent = _parent; parent != null; parent = parent._parent) {
      if (parent._pointer != null) return parent;
    }
    return null;
  }

  /// 整组共用最外层指针弹窗的命中记录，包括中间的元素弹窗。
  _PointerDismiss? get _pointerDismiss => _parent?._pointerDismiss ?? _pointer?._dismiss;

  /// 仅替换下一层活动的指针分支。退场面板仍由 PopupState 跟踪至真正移除。
  void _closePointerBranches() {
    for (final child in _children.toList()) {
      if (!child.isOpen) continue;
      if (child._pointer == null) {
        child._closePointerBranches();
      } else {
        child.close();
      }
    }
  }
}

/// 每组指针弹窗只观察所在视图，外部按下或滚动时关闭根层。
final class _PointerDismiss {
  _PointerDismiss(this._close, this._focusOutside);

  static _PointerDismiss? _active;

  final VoidCallback _close;
  final FocusNode? Function() _focusOutside;
  VoidCallback? _stopObserving;
  PointerEvent? _insideEvent;

  static FocusNode? get focusOutside => _active == null ? FocusManager.instance.primaryFocus : _active!._focusOutside();

  /// 接管监听。关闭旧组的回调可能打开另一组，返回值表示本组是否仍处于活动状态。
  bool activate(int viewId) {
    final previous = _active;
    previous?.deactivate();
    final stop = _stopObserving = EventEngin.observe(_handlePointer, viewId: viewId);
    _active = this;
    if (previous != this) previous?._close();
    return identical(_stopObserving, stop);
  }

  /// 退场时立即停止监听；保留焦点来源，让接续打开的弹窗能找回原控件。
  void stopListening() {
    _stopObserving?.call();
    _stopObserving = null;
    _insideEvent = null;
  }

  void deactivate() {
    stopListening();
    if (_active == this) _active = null;
  }

  void markInside(PointerEvent event) {
    if (_stopObserving != null) _insideEvent = event.original ?? event;
  }

  void _handlePointer(PointerEvent event) {
    if (event is! PointerDownEvent && event is! PointerScrollEvent && event is! PointerPanZoomStartEvent) return;
    final inside = identical(_insideEvent, event.original ?? event);
    _insideEvent = null;
    if (!inside) _close();
  }
}
