part of '../menu.dart';

/// 键盘操作两端共用。外接键盘也能进入触屏子菜单，但焦点不会改变按压反馈。
extension _MenuKeyboard on _MenuState {
  KeyEventResult _unhandledKey(KeyEvent event) => _root.widget.onUnhandledKey?.call(event) ?? .ignored;

  /// 子菜单在独立浮层中，不能依赖焦点树把未命中的按键转发给父菜单。
  bool _handleShortcut(KeyEvent event) {
    if (event is! KeyDownEvent || event.synthesized) return false;
    for (_MenuState? menu = this; menu != null; menu = menu.widget._parent) {
      for (final item in menu.widget.items) {
        final shortcut = item.shortcut;
        if (shortcut == null || shortcut.trigger != event.logicalKey || item.children.isNotEmpty) continue;
        if (!shortcut.accepts(event, HardwareKeyboard.instance)) continue;
        // 禁用命令仍占用组合键，避免穿透到父菜单或底层编辑器。
        if (!item.disabled && Popup.maybeOf(context)?.isOpen != false) {
          _invoke(item);
        }
        return true;
      }
    }
    return false;
  }

  KeyEventResult _onKey(FocusNode scope, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    if (_handleShortcut(event)) return .handled;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.tab:
        _interaction.cancelHover();
        return _unhandledKey(event); // 未安装菜单栏时保留原有的焦点遍历策略。
      case LogicalKeyboardKey.arrowDown:
        _interaction.cancelHover();
        scope.nextFocus();
      case LogicalKeyboardKey.arrowUp:
        _interaction.cancelHover();
        scope.previousFocus();
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.escape:
        _interaction.cancelPending();
        final owner = _open == null ? widget._parent : this;
        if (owner != null) {
          owner._close(restoreFocus: true);
        } else if (event.logicalKey == LogicalKeyboardKey.escape && widget.onClose != null) {
          widget.onClose!();
        } else {
          return _unhandledKey(event);
        }
      default:
        return _unhandledKey(event);
    }
    return .handled;
  }

  /// 这两类按键会在行内消费，必须先匹配组合键（例如 Ctrl+Enter）。
  void _onRowKey(KeyEventDetails event, bool branch, _Activate activate) {
    final key = event.logicalKey;
    final expand = branch && key == LogicalKeyboardKey.arrowRight;
    final enter = key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter;
    if (!expand && !enter) return;
    if (_handleShortcut(event.originalEvent)) {
      event.preventDefault();
    } else if (expand) {
      event.preventDefault();
      activate(enter: .keyboard);
    }
  }
}
