part of '../popup.dart';

/// 不抢焦点的短暂浮层共享一个入口。Flutter 会调用所有 early handler，
/// 为每个浮层单独监听会让同一次 Escape 连关两层。
@internal
abstract final class PassiveEscape {
  static final _active = <State, VoidCallback>{};

  /// 只在浮层打开时登记；重排、刷新内容不改变层序。
  static void add(State owner, VoidCallback dismiss) {
    if (_active.isEmpty) {
      FocusManager.instance.addEarlyKeyEventHandler(_handle);
      HardwareKeyboard.instance.addHandler(_withoutFocus);
    }
    _active[owner] = dismiss;
  }

  /// 先于退场动画撤销，允许下一次按键立即到达下层。
  static void remove(State owner) {
    if (_active.isEmpty || _active.remove(owner) == null || _active.isNotEmpty) return;
    FocusManager.instance.removeEarlyKeyEventHandler(_handle);
    HardwareKeyboard.instance.removeHandler(_withoutFocus);
  }

  // 独立 Overlay 没有主焦点时，FocusManager 不分发按键。
  static bool _withoutFocus(KeyEvent event) => FocusManager.instance.primaryFocus == null && _handle(event) == .handled;

  static KeyEventResult _handle(KeyEvent event) {
    if (!Shortcut.escape.matches(event)) return .ignored;
    final focus = FocusManager.instance.primaryFocus?.context;
    for (final owner in _active.keys.toList().reversed) {
      if (!owner.mounted || ModalRoute.isCurrentOf(owner.context) == false) continue;
      if (focus != null && View.maybeOf(focus) != View.maybeOf(owner.context)) continue;
      if (owner is PopupState) {
        final panel = owner._active?.key.currentContext;
        if (!owner.isOpen || panel == null || !Visibility.of(panel)) continue;
        if (focus != null) {
          // 新打开的命令菜单优先。目标或面板内的按键仍沿原焦点链分发，允许子控件否决。
          final menu = Popup.maybeOf(focus);
          if (menu != null && menu._openOrder > owner._openOrder) return .ignored;
          if (owner.widget.dismissOn.contains(PopupDismiss.escape) &&
              (menu == owner || focus.findAncestorStateOfType<PopupState>() == owner)) {
            return .ignored;
          }
        }
      }
      _active[owner]!();
      return .handled;
    }
    return .ignored;
  }
}
