part of '../popup.dart';

/// 仅指针模式接管焦点和全局关闭路由。父子关系由 PopupState 统一维护。
class _PointerBehavior {
  _PointerBehavior(this.owner);
  final PopupState owner;
  final _focus = FocusScopeNode();
  late final _dismiss = _PointerDismiss(owner.close, _focusOutside);
  FocusNode? _previousFocus;
  bool _holdingFocus = false;
  PointerDownEvent? _down;
  Offset _hoverPoint = Offset.zero;

  bool beforeOpen() {
    if (!owner.isOpen) {
      _previousFocus = _PointerDismiss.focusOutside;
      final parent = owner._pointerParent;
      if (parent == null) {
        if (!_dismiss.activate(_down?.viewId ?? View.of(owner.context).viewId)) return false;
      } else {
        parent._closePointerBranches();
      }
    }
    _stopHoldingFocus();
    if (_down case final event?) owner._pointerDismiss?.markInside(event);
    return true;
  }

  void afterOpen() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (owner.mounted && owner.isOpen && !_focus.hasFocus) _focus.requestFocus();
  });

  void afterClose() {
    _dismiss.stopListening();
    // 保留当前行的焦点样式，但必须在按键送达焦点行之前拦截，避免再次执行命令。
    if (_focus.hasFocus && !_holdingFocus) {
      _holdingFocus = true;
      FocusManager.instance.addEarlyKeyEventHandler(_blockKeys);
    }
  }

  KeyEventResult _blockKeys(KeyEvent event) => _focus.hasFocus ? KeyEventResult.handled : KeyEventResult.ignored;

  void _stopHoldingFocus() {
    if (!_holdingFocus) return;
    _holdingFocus = false;
    FocusManager.instance.removeEarlyKeyEventHandler(_blockKeys);
  }

  /// 只在当前面板真正移除时归还焦点。期间已聚焦其他控件时不要抢回。
  void onPanelRemoved() {
    _stopHoldingFocus();
    _dismiss.deactivate();
    final previous = _previousFocus;
    _previousFocus = null;
    if (_focus.hasFocus && previous != null && FocusUtil.canRestoreFocus(previous)) {
      FocusUtil.requestFocus(previous, reason: .lifecycle);
    }
  }

  FocusNode? _focusOutside() => _focus.hasFocus ? _previousFocus : FocusManager.instance.primaryFocus;

  Widget panel(_Panel panel, bool enabled, Widget child) {
    // 同一焦点域只属于当前面板，旧坐标退场中的面板不再持有交互资源。
    if (panel != owner._active) return child;
    return CallbackShortcuts(
      bindings: {Shortcut.escape: owner.close},
      child: FocusScope(node: _focus, autofocus: enabled, descendantsAreTraversable: enabled, child: child),
    );
  }

  void dispose() {
    _stopHoldingFocus();
    _dismiss.deactivate();
    _focus.dispose();
  }
}
