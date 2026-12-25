part of 'shortcut.dart';

/// 快捷键的按键文案与组合顺序。只做平台显示适配，不参与命令匹配。
extension _ShortcutLabel on Shortcut {
  String get _displayLabel {
    if (Shortcut._apple) {
      return [if (control) '⌃', if (alt) '⌥', if (shift) '⇧', if (meta) '⌘', _appleKeyLabel].join();
    }
    return [
      if (control) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift',
      if (meta) defaultTargetPlatform == TargetPlatform.windows ? 'Win' : 'Meta',
      _keyLabel,
    ].join('+');
  }

  /// Apple 菜单区分主键盘的 Return 和数字键盘的 Enter；其余未列出的键沿用通用键名。
  String get _appleKeyLabel => switch (trigger) {
    LogicalKeyboardKey.enter => '↩',
    LogicalKeyboardKey.numpadEnter => '⌤',
    LogicalKeyboardKey.escape => '⎋',
    LogicalKeyboardKey.tab => '⇥',
    LogicalKeyboardKey.home => '↖',
    LogicalKeyboardKey.end => '↘',
    LogicalKeyboardKey.pageUp => '⇞',
    LogicalKeyboardKey.pageDown => '⇟',
    LogicalKeyboardKey.clear => '⌧',
    LogicalKeyboardKey.capsLock => '⇪',
    _ => _keyLabel,
  };

  String get _keyLabel => switch (trigger) {
    LogicalKeyboardKey.space => '␣',
    LogicalKeyboardKey.backspace => '⌫',
    LogicalKeyboardKey.delete => '⌦',
    LogicalKeyboardKey.arrowUp => '↑',
    LogicalKeyboardKey.arrowDown => '↓',
    LogicalKeyboardKey.arrowLeft => '←',
    LogicalKeyboardKey.arrowRight => '→',
    LogicalKeyboardKey.escape => 'Esc',
    LogicalKeyboardKey.numpadEnter => 'Num Enter',
    LogicalKeyboardKey.pageUp => 'PgUp',
    LogicalKeyboardKey.pageDown => 'PgDn',
    LogicalKeyboardKey.insert => 'Ins',
    LogicalKeyboardKey.scrollLock => 'ScrLk',
    LogicalKeyboardKey.printScreen => 'PrtSc',
    LogicalKeyboardKey.contextMenu => 'Menu',
    _ => trigger.keyLabel,
  };
}
