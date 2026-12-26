part of 'focus.dart';

/// 一次请求与实际焦点交接匹配后，旧节点和新节点均可读取，互不消费。
final class _FocusChange {
  const _FocusChange(this.previous, this.target, this.reason);

  final FocusNode? previous;
  final FocusNode target;
  final FocusReason reason;

  bool matches(FocusNode node, FocusNode? current) => target == current && (node == previous || node == current);
}

/// 只供内核读取来源。调用方通过 FocusUtil 发起请求，不直接写入或消费标记。
@internal
abstract final class FocusOrigin {
  /// 会发起「键盘导航」的按键：遍历键 + F10（菜单栏键盘模式）。
  ///
  /// 只认这些键，才符合 CSS `:focus-visible`：Tab / Shift+Tab / 方向键 / Home /
  /// End / PageUp / PageDown / F10 换焦点亮焦点环；Enter、Escape、空格和普通
  /// 字母键只做激活/取消/输入，不自行开启焦点指示。
  /// [LogicalKeyboardKey] 没有原始相等语义（`==` 按 keyId），因此不能用 const 集合。
  static final Set<LogicalKeyboardKey> _navigationKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.f10,
  };

  /// 没有明确来源时只认仍按着的导航键，不用桌面鼠标也会触发的 traditional。
  /// Alt / Meta 组合用于历史或空间导航，不作为控件遍历。
  static bool get keyboardNavigationInFlight {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed || keyboard.isMetaPressed) return false;
    for (final key in keyboard.logicalKeysPressed) {
      if (_navigationKeys.contains(key)) return true;
    }
    return false;
  }

  // Flutter 会合并同一轮未提交的请求。用请求对象而非枚举值识别被覆盖的请求。
  static final _pending = Expando<_FocusChange>('FocusUtil.pending');

  // onBlur 可能在 onFocus 之前发起下一次请求。旧交接在本轮通知结束前仍可读。
  static final _delivering = Expando<_FocusChange>('FocusUtil.delivering');

  static _FocusChange _begin(FocusManager manager, FocusNode target, FocusReason? reason) {
    final current = manager.primaryFocus;
    final pending = _pending[manager];
    if (pending != null && pending.previous != current && pending.target == current) {
      _delivering[manager] = pending;
    }
    // 请求作用域会沿已更新的焦点历史落到叶节点，不能把同域任意后代都算作本次请求。
    while (target is FocusScopeNode && target.focusedChild != null) {
      target = target.focusedChild!;
    }
    final change = _FocusChange(current, target, reason ?? inferred);
    _pending[manager] = change;
    return change;
  }

  /// 未经过 FocusUtil 的原生遍历仍按导航键推断。
  static FocusReason get inferred => keyboardNavigationInFlight ? FocusReason.keyboard : FocusReason.programmatic;

  /// 只认可实际提交的目标。强制同步视觉状态时不能把未生效的来源提前用掉。
  static FocusReason? reasonFor(FocusNode node) {
    final manager = FocusManager.instance;
    final current = manager.primaryFocus;
    final active = _delivering[manager];
    if (active != null && active.matches(node, current)) return active.reason;
    final change = _pending[manager];
    return change != null && change.matches(node, current) ? change.reason : null;
  }
}
