import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent, LogicalKeyboardKey;

import '../../../flutter_widgets.dart' show SingleActivator;

part 'label.dart';

/// 跨平台快捷键。可直接作为 Flutter 的 [SingleActivator] 使用，也可以用 [matches]
/// 匹配焦点控件收到的按键。只描述按键组合，不注册监听、不决定作用域或执行命令。
///
/// 例如 `const Shortcut(LogicalKeyboardKey.keyS, primary: true, shift: true)`
/// 在 macOS 上显示并匹配 ⇧⌘S，在 Windows 上显示并匹配 Ctrl+Shift+S。
class Shortcut extends SingleActivator {
  /// [trigger] 是主键。显式修饰键与 [primary] 合并，不会自动把 Control 替换成 Command。
  const Shortcut(super.trigger, {this.primary = false, super.control, super.alt, super.shift, super.meta})
    : super(includeRepeats: false);

  /// 使用平台的主要命令键：macOS、iOS 为 Command，其余平台为 Control。
  final bool primary;

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get control => super.control || (primary && !_apple);

  @override
  bool get meta => super.meta || (primary && _apple);

  /// 按当前键盘状态精确匹配主键和全部修饰键，忽略抬起、重复与合成事件。
  bool matches(KeyEvent event) => accepts(event, HardwareKeyboard.instance);

  /// 直接匹配与 Flutter 的快捷键绑定使用相同规则。先过滤主键，避免遍历命令时
  /// 为无关按键查询修饰键。同步设备状态的合成按下不应执行命令。
  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      !event.synthesized && event.logicalKey == trigger && super.accepts(event, state);

  /// 当前平台的快捷键提示文本。Apple 平台使用系统按键符号。
  String get label => _displayLabel;

  /// 取消当前操作或关闭浮层，不带修饰键。
  static const escape = Shortcut(LogicalKeyboardKey.escape);

  /// 复制。
  static const copy = Shortcut(LogicalKeyboardKey.keyC, primary: true);

  /// 剪切。
  static const cut = Shortcut(LogicalKeyboardKey.keyX, primary: true);

  /// 粘贴。
  static const paste = Shortcut(LogicalKeyboardKey.keyV, primary: true);

  /// 全选。
  static const selectAll = Shortcut(LogicalKeyboardKey.keyA, primary: true);

  /// 撤销。
  static const undo = Shortcut(LogicalKeyboardKey.keyZ, primary: true);

  /// 重做。Windows 使用 Ctrl+Y，其他平台使用主命令键加 Shift+Z。
  static Shortcut get redo => defaultTargetPlatform == TargetPlatform.windows
      ? const Shortcut(LogicalKeyboardKey.keyY, primary: true)
      : const Shortcut(LogicalKeyboardKey.keyZ, primary: true, shift: true);

  /// 保存。
  static const save = Shortcut(LogicalKeyboardKey.keyS, primary: true);
}
