part of '../div.dart';

/// 当前读者与最近的 [Div] 之间的只读样式视图。
///
/// 只定位一次祖先，不缓存样式值。每次构建时重新获取，不要跨换父或卸载保存。
final class StyleContext {
  /// 允许没有 [Div] 祖先。需要判空时优先使用 [Div.maybeOf]。
  StyleContext(BuildContext context) : this._(context as Element, DivInheritance.nearest(context));

  const StyleContext._(this._reader, this._host, [this._brightness]);

  final Element _reader;
  final DivElement? _host;
  final Brightness? _brightness;

  /// 最近的逻辑 Div 节点，不订阅变化。不要在异步操作后沿用已卸载的节点。
  /// 需要容许没有祖先的情况时使用 Div.maybeOf(context)?.element。
  DivElement get element => _host ?? (throw StateError('当前上下文没有 Div 祖先。'));

  /// 优先使用 [Div.of] 指定的明暗，否则订阅最近的主题或平台明暗。
  Brightness get brightness => _brightness ?? (ThemeModeProvider.isDark(_reader) ? .dark : .light);

  /// 当前主题是否为暗色。
  bool get isDark => brightness == .dark;

  /// 读取级联后的正文样式，并订阅文字样式的变化。
  flutter.TextStyle get textStyle => _host?.readTextStyleForBuild(_reader) ?? const flutter.TextStyle();

  /// 选区颜色沿祖先逐项继承，未声明的颜色为 null。
  flutter.TextStyle get selectionStyle {
    final paint = _host?.resolveSelectionPaint(reader: _reader);
    return flutter.TextStyle(backgroundColor: paint?.bgColor, color: paint?.color);
  }

  /// 读取并订阅合并后的变量，未定义时返回 null。
  ///
  /// 默认按 [Div.of] 指定的明暗或当前主题读取；[brightness] 可单独指定本次读取的表。
  /// [reverse] 读取默认表的另一张表，不反转颜色，不能与本次的 [brightness] 同时使用。
  T? getVar<T extends Object>(Object key, {Brightness? brightness, bool reverse = false}) {
    assert(brightness == null || !reverse, 'getVar 的 brightness 与 reverse 不能同时使用。');
    if (_brightness != null) {
      brightness ??= reverse ? _brightness.reverse : _brightness;
      reverse = false;
    }
    final value = _host?.readVariableForBuild(_reader, key, brightness: brightness, reverse: reverse);
    if (value == null) return null;
    if (value is T) return value;

    // 处理一下 int -> double 类型，其它不匹配的类型将抛出异常
    if (T == double && value is int) return value.toDouble() as T;
    throw _VarTypeError(key, T, value.runtimeType);
  }

  /// 读取祖先提供的组件样式，再合并实例显式指定的属性。只订阅 [key]。
  Style? getStyle(Object key, [Style? style]) => getVar<Style>(key)?.merge(style) ?? style;

  /// 鼠标是否悬停，读取时订阅 [Style.onHover] 对应的状态。
  bool get hasHover => _has(DivState.hovered);

  /// 是否处于指针或键盘按压反馈状态，读取时订阅 [Style.onTap] 对应的状态。
  bool get hasTap => _has(DivState.pressed);

  /// 自身是否拥有焦点，读取时订阅 [Style.onFocus] 对应的状态。
  bool get hasFocus => _has(DivState.focused);

  /// 自身或后代是否拥有焦点，读取时订阅 [Style.onFocusWithin] 对应的状态。
  bool get hasFocusWithin => _has(DivState.focusWithin);

  /// 是否显示键盘导航焦点，读取时订阅 [Style.onFocusVisible] 对应的状态。
  bool get hasFocusVisible => _has(DivState.focusVisible);

  /// 是否选中，读取并订阅 [Style.onSelected] 对应的状态位。
  bool get isSelected => _has(DivState.selected);

  /// 是否禁用，读取时订阅 [Style.onDisabled] 对应的状态。
  bool get isDisabled => _has(DivState.disabled);

  bool _has(DivState state) => _host?.readStateForBuild(_reader, state) ?? false;
}

final class _VarTypeError extends TypeError {
  _VarTypeError(this.key, this.expected, this.actual);

  final Object key;
  final Type expected;
  final Type actual;

  @override
  String toString() => 'TypeError: 样式变量 "$key" 需要 $expected，实际为 $actual。请检查 Style.vars 中的声明。';
}
