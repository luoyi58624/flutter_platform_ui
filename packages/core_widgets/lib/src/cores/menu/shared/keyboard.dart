part of '../menu.dart';

/// 键盘操作两端共用。外接键盘也能进入触屏子菜单，但焦点不会改变按压反馈。
extension _MenuKeyboard on _MenuState {
  /// 键盘与行尾图标遵循阅读方向，不随视口边缘的物理翻转而改变。
  LogicalKeyboardKey get _expandKey =>
      Directionality.of(context) == .rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight;

  KeyEventResult _unhandledKey(KeyEvent event) => _root.widget.onUnhandledKey?.call(event) ?? .ignored;

  /// 子菜单在独立浮层中，不能依赖焦点树把未命中的按键转发给父菜单。
  bool _handleShortcut(KeyEvent event) {
    if (event is! KeyDownEvent || event.synthesized) return false;
    for (_MenuState? menu = this; menu != null; menu = menu.widget._parent) {
      for (final item in menu.widget.items) {
        if (item.children.isNotEmpty || item.shortcut?.matches(event) != true) continue;
        // 禁用命令仍占用组合键，避免穿透到父菜单或底层编辑器。
        if (!item.disabled && Popup.maybeOf(context)?.isOpen != false) {
          _invoke(item);
        }
        return true;
      }
    }
    return false;
  }

  /// 助记键只查当前层，不会从子菜单跳回父菜单执行同名操作。
  bool _handleAccessKey(KeyEvent event) {
    final resolve = widget.accessKey;
    if (resolve == null || event is! KeyDownEvent || event.synthesized) return false;
    final label = event.logicalKey.keyLabel;
    if (label.length != 1 || !Shortcut(event.logicalKey).matches(event)) return false;
    final key = label.toUpperCase();
    for (final (index, item) in widget.items.indexed) {
      if (item.isGroup || item.isDivider || resolve(item)?.toUpperCase() != key) continue;
      if (item.disabled || Popup.maybeOf(context)?.isOpen == false) return true;
      if (item.children.isEmpty) {
        _invoke(item);
      } else {
        _interaction._anchors[index]?.activate(enter: .keyboard);
      }
      return true;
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
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight when event.logicalKey != _expandKey:
      case LogicalKeyboardKey.escape when Shortcut.escape.matches(event):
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
        if (_handleAccessKey(event)) return .handled;
        return _unhandledKey(event);
    }
    return .handled;
  }

  /// 这两类按键会在行内消费，必须先匹配组合键（例如 Ctrl+Enter）。
  void _onRowKey(KeyEventDetails event, bool branch, _Activate activate) {
    final key = event.logicalKey;
    final expand = branch && key == _expandKey;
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
