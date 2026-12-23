part of '../index.dart';

// 仅指针模式接管菜单链、焦点和全局关闭路由。
class _PointerBehavior {
  _PointerBehavior(this.owner);
  final ElPopupState owner;
  final _focus = FocusScopeNode();
  final _branch = MenuBranch();
  late final _dismiss = MenuPointerDismiss(owner.close, _focusOutside);
  MenuScope? parent;
  FocusNode? _previousFocus;
  bool _holdingFocus = false;
  PointerDownEvent? _down;
  Offset _hoverPoint = Offset.zero;

  MenuPointerDismiss get _pointerDismiss => parent?.pointerDismiss ?? _dismiss;

  bool beforeOpen() {
    if (!owner.isOpen) {
      _previousFocus = MenuPointerDismiss.focusOutside;
      if (parent == null) {
        if (!_dismiss.activate()) return false;
      } else {
        parent!.branch
          ..activate(owner.close)
          ..attach(_dismissNow);
      }
    }
    _stopHoldingFocus();
    if (_down case final event?) _pointerDismiss.markInside(event);
    return true;
  }

  void afterOpen() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (owner.mounted && owner.isOpen && !_focus.hasFocus) _focus.requestFocus();
  });

  void afterClose() {
    _dismiss.stopListening();
    _branch.dismissChildren();
    parent?.branch.remove(owner.close);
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
    if (_focus.hasFocus && _previousFocus?.context != null) _previousFocus!.requestFocus();
    _previousFocus = null;
  }

  void _dismissNow() => owner.close(immediate: true);
  FocusNode? _focusOutside() => _focus.hasFocus ? _previousFocus : FocusManager.instance.primaryFocus;
  void _closeChain() {
    owner.close();
    parent?.close();
  }

  Widget panel(_Panel panel, bool enabled, Widget child) {
    // 同一焦点域只属于当前面板，旧坐标退场中的面板不再持有交互资源。
    if (panel != owner._active) return child;
    return MenuScope(
      groupId: parent?.groupId ?? owner,
      close: _closeChain,
      branch: _branch,
      pointerDismiss: _pointerDismiss,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): owner.close},
        child: FocusScope(node: _focus, autofocus: enabled, descendantsAreTraversable: enabled, child: child),
      ),
    );
  }

  void dispose() {
    _stopHoldingFocus();
    _dismiss.deactivate();
    parent?.branch
      ?..remove(owner.close)
      ..detach(_dismissNow);
    _branch.dismissChildren();
    _focus.dispose();
  }
}
