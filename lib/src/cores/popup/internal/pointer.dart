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
    if (_down case final event?) _pointerDismiss.markInside(event);
    return true;
  }

  void afterOpen() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (owner.mounted && owner.isOpen && !_focus.hasFocus) _focus.requestFocus();
  });

  void afterClose() {
    _dismiss.deactivate();
    _branch.dismissChildren();
    parent?.branch.remove(owner.close);
    if (_focus.hasFocus && _previousFocus?.context != null) _previousFocus!.requestFocus();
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
        child: FocusScope(
          node: _focus,
          autofocus: true,
          canRequestFocus: enabled,
          descendantsAreFocusable: enabled,
          child: child,
        ),
      ),
    );
  }

  void dispose() {
    _dismiss.deactivate();
    parent?.branch
      ?..remove(owner.close)
      ..detach(_dismissNow);
    _branch.dismissChildren();
    _focus.dispose();
  }
}
