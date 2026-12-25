part of 'menu_bar.dart';

/// 在顶层和弹出的面板之间接力处理快捷键、Tab 和方向键。
extension _MenuBarKeyboard on MenuBarState {
  /// 菜单栏快捷键只在栏或其面板持焦时匹配；禁用祖先仍占用组合键但不执行命令。
  bool _shortcut(KeyEvent event) {
    if (widget.disabled || event is! KeyDownEvent || event.synthesized) return false;
    bool visit(List<MenuItem> items, bool disabled) {
      for (final item in items) {
        if (item.isGroup || item.isDivider) continue;
        if (item.children.isNotEmpty) {
          if (visit(item.children, disabled || item.disabled)) return true;
        } else if (item.shortcut?.accepts(event, HardwareKeyboard.instance) == true) {
          if (!disabled && !item.disabled) {
            final previous = FocusManager.instance.primaryFocus;
            try {
              item.onPressed?.call();
            } finally {
              FocusManager.instance.applyFocusChangesIfNeeded();
              if (mounted) close(restoreFocus: previous == FocusManager.instance.primaryFocus);
            }
          }
          return true;
        }
      }
      return false;
    }

    return visit(widget.items, false);
  }

  /// 子菜单把未处理按键转交此处；顶层按键已查过快捷键，直接进入导航。
  KeyEventResult _menuKey(KeyEvent event) => _shortcut(event) ? .handled : _navigate(event);

  KeyEventResult _navigate(KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.tab) {
      final entry = _active ?? _entry;
      close(restoreFocus: false);
      final node = _nodes[entry];
      if (node != null) FocusUtil.requestFocus(node, reason: .keyboard, immediate: true);
      if (HardwareKeyboard.instance.isShiftPressed) {
        node?.previousFocus();
      } else {
        node?.nextFocus();
      }
      return .handled;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return .ignored;
    }
    final enabled = _enabled;
    if (enabled.isEmpty) return .ignored;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      final direction = (key == LogicalKeyboardKey.arrowRight ? 1 : -1) * (Directionality.of(context) == .rtl ? -1 : 1);
      final next = enabled[(enabled.indexOf(_active ?? _entry ?? enabled.first) + direction) % enabled.length];
      if (_active != null && _item(next)!.children.isNotEmpty) {
        open(next, reason: .keyboard);
      } else {
        close(restoreFocus: false);
        focusItem(next);
      }
      return .handled;
    }
    return .ignored;
  }

  void _rootKey(KeyEventDetails event, Object key) {
    if (event.defaultPrevented) return;
    if (_shortcut(event.originalEvent)) {
      event.preventDefault();
      event.stopPropagation();
      return;
    }
    final logical = event.logicalKey;
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return;
    }
    if (logical == LogicalKeyboardKey.arrowDown || logical == LogicalKeyboardKey.arrowUp) {
      open(key, last: logical == LogicalKeyboardKey.arrowUp, reason: .keyboard);
    } else if (logical == LogicalKeyboardKey.home || logical == LogicalKeyboardKey.end) {
      if (_enabled.isNotEmpty) focusItem(logical == LogicalKeyboardKey.home ? _enabled.first : _enabled.last);
    } else if (logical == LogicalKeyboardKey.escape) {
      close();
    } else if (_navigate(event.originalEvent) != .handled) {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
  }
}
