import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../official_widgets.dart' show SingleActivator;

/// 菜单快捷键。可直接作为 Flutter 的 [SingleActivator] 使用，不响应长按重复事件。
///
/// 例如 `const ElShortcut(LogicalKeyboardKey.keyS, primary: true, shift: true)`
/// 在 macOS 上显示并匹配 ⇧⌘S，在 Windows 上显示并匹配 Ctrl+Shift+S。
class ElShortcut extends SingleActivator {
  /// [trigger] 是主键。显式修饰键与 [primary] 合并，不会自动把 Control 替换成 Command。
  const ElShortcut(super.trigger, {this.primary = false, super.control, super.alt, super.shift, super.meta})
    : super(includeRepeats: false);

  /// 使用平台的主要命令键：macOS、iOS 为 Command，其余平台为 Control。
  final bool primary;

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get control => super.control || (primary && !_apple);

  @override
  bool get meta => super.meta || (primary && _apple);

  /// 菜单提示文本。Apple 平台按系统菜单惯例显示，其他平台仅将方向、空格、退格和删除键符号化。
  String get label {
    if (_apple) {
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

  /// 复制。
  static const copy = ElShortcut(LogicalKeyboardKey.keyC, primary: true);

  /// 剪切。
  static const cut = ElShortcut(LogicalKeyboardKey.keyX, primary: true);

  /// 粘贴。
  static const paste = ElShortcut(LogicalKeyboardKey.keyV, primary: true);

  /// 全选。
  static const selectAll = ElShortcut(LogicalKeyboardKey.keyA, primary: true);

  /// 撤销。
  static const undo = ElShortcut(LogicalKeyboardKey.keyZ, primary: true);

  /// 重做。Windows 使用 Ctrl+Y，其他平台使用主命令键加 Shift+Z。
  static ElShortcut get redo => defaultTargetPlatform == TargetPlatform.windows
      ? const ElShortcut(LogicalKeyboardKey.keyY, primary: true)
      : const ElShortcut(LogicalKeyboardKey.keyZ, primary: true, shift: true);

  /// 保存。
  static const save = ElShortcut(LogicalKeyboardKey.keyS, primary: true);
}
