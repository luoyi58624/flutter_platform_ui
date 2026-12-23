part of 'index.dart';

/// 普通按钮、图标按钮和组内项共用同一条激活路径。加载暂停激活，禁用还会撤销焦点。
ElView _buttonSurface({
  Key? key,
  required ElStyle style,
  required Object? child,
  required bool disabled,
  required VoidCallback? onPressed,
  bool selected = false,
  bool loading = false,
  bool autofocus = false,
  FocusNode? focusNode,
  String? semanticLabel,
  ElEvent? event,
}) {
  final enabled = !disabled && !loading;
  final customKeys = event?.hasKeyboardCallback ?? false;

  void activate(ElTapEventDetails tap) {
    if (!enabled || tap.keyEvent != null && customKeys) return;
    event?.onTap?.call(tap);
    if (!tap.defaultPrevented) onPressed?.call();
  }

  void click([KeyEvent? key]) => activate(
    ElTapEventDetails(originalEvent: key, globalPosition: Offset.zero, localPosition: Offset.zero, tapCount: 1),
  );

  // Enter 首按由 ElView 派发点击。这里只补充连续按键和空格抬起。
  void keyDown(ElKeyEventDetails e) {
    if (!e.hasPrimaryFocus || !enabled || e.defaultPrevented) return;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (e.originalEvent is KeyRepeatEvent) {
        click(e.originalEvent);
        e.preventDefault();
      }
    } else if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.escape && e.keyboardTapMatched) {
      e.preventDefault();
    }
  }

  void keyUp(ElKeyEventDetails e) {
    if (enabled && e.logicalKey == LogicalKeyboardKey.space && e.keyboardTapMatched && !e.defaultPrevented) {
      click(e.originalEvent);
      e.preventDefault();
    }
  }

  // 调用方接管任一键盘阶段时，其余阶段也不再追加按钮默认动作。
  final handlers = event == null
      ? ElEvent(onTap: activate, onKeyDown: keyDown, onKeyUp: keyUp)
      : customKeys
      ? event.copyWith(onTap: activate)
      : event.copyWith(onTap: activate, onKeyDown: keyDown, onKeyUp: keyUp);
  return ElView(
    key: key,
    style: style,
    disabled: disabled,
    selected: selected,
    event: disabled ? event : handlers,
    focusNode: focusNode,
    autofocus: autofocus,
    semantics: ElSemantics(
      container: true,
      mergeDescendants: true,
      button: true,
      label: semanticLabel,
      selected: selected ? true : null,
      enabled: enabled,
      onTap: !enabled
          ? null
          : event?.onTap == null
          ? onPressed
          : click,
    ),
    child: child,
  );
}
