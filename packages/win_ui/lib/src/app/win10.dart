part of 'index.dart';

extension on WinComponents {
  // Win32 选中文字独立于窗口标题栏的强调色。
  Style get _win10 => _palette(
    font: 14,
    primary: const .new(0xff0078d4),
    selection: const .new(bgColor: .new(0xff0078d7), color: .new(0xffffffff)),
  );
}

/// Fluent 是局部外观。先在作用域设置按钮预设，内部的 Div 仍能按字段覆盖。
class _WinFluentElement extends InheritedElement {
  _WinFluentElement(WinFluent super.widget);

  static const _choice = Style(minWidth: 0, minHeight: 32);
  static const _style = Style(
    vars: {
      Tokens.button: ButtonThemeData(
        minWidth: 64,
        minHeight: 32,
        blockMinHeight: 32,
        rounded: 0,
        fontSize: 14,
        fontWeight: .normal,
        iconSize: 14,
        bgColor: .new(0xffcccccc),
        borderWidth: 2,
        borderColor: .new(0xffcccccc),
        padding: .symmetric(horizontal: 12, vertical: 3),
      ),
      Tokens.iconButton: IconButtonThemeData(size: 32, iconSize: 16, rounded: 0),
      Tokens.checkbox: _choice,
      Tokens.slider: SliderThemeData(height: 32, trackHeight: 2, settleDuration: .new(milliseconds: 80)),
      Tokens.radio: RadioThemeData(size: 20, style: _choice, spacing: 8),
      Tokens.switchControl: SwitchThemeData(
        style: _choice,
        trackStyle: .new(width: 44, height: 20, padding: .symmetric(horizontal: 5)),
        thumbStyle: .new(width: 10, height: 10),
      ),
    },
    onDark: .new(
      vars: {Tokens.button: ButtonThemeData(bgColor: .new(0xff555555), borderColor: .new(0xff555555))},
    ),
  );

  @override
  Widget build() {
    final scope = widget as WinFluent;
    Style? style;
    if (scope.enabled) {
      style = _style;
    } else if (findAncestorWidgetOfExactType<WinFluent>() != null) {
      // 在 Fluent 页面内显式关掉现代外观时，恢复当前桌面版本。
      final desktop = WinComponents(win7: Div.of(this).getVar<bool>(#win7) == true);
      style = .new(
        vars: {
          Tokens.button: desktop._button,
          Tokens.iconButton: desktop._iconButton,
          Tokens.checkbox: WinComponents._choice,
          Tokens.radio: WinComponents._radio,
          Tokens.slider: desktop._slider,
          Tokens.switchControl: desktop._switch,
        },
        onDark: .new(vars: {Tokens.button: desktop._darkButton}),
      );
    }
    return Div(style: style, child: scope.child);
  }
}
