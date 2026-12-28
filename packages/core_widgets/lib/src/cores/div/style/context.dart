import 'package:flutter/painting.dart' as flutter show TextStyle;

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show DivState, Style;
import '../element/element.dart' show DivElement, DivInheritance, DivInput;
import 'internal/dependency_scope.dart' show StyleDependencyScope;
import 'theme_mode.dart' show ThemeModeProvider;

/// 只读样式视图，按读取的状态与变量订阅变化。
///
/// 直接构造不检查祖先是否存在 Div；需要判空时使用 `Div.maybeOf(context)`。
/// 运行时仍是原 [BuildContext]，不分配包装对象，也不缓存可能随换父改变的宿主。
/// 请通过 [StyleContext] 静态类型访问成员，而不是通过 `dynamic` 调用。
extension type StyleContext(BuildContext _context) {
  /// 最近的逻辑 Div 节点，不订阅变化。不要在异步操作后沿用已卸载的节点。
  /// 需要容许没有祖先的情况时使用 Div.maybeOf(context)?.element。
  DivElement get element => StyleDependencyScope.maybeHostOf(_context) ?? (throw StateError('当前上下文没有 Div 祖先。'));

  /// 当前主题是否为暗色，读取时订阅最近的主题模式，未指定时跟随平台。
  bool get isDark => ThemeModeProvider.isDark(_context);

  /// 读取级联后的正文样式，并订阅文字样式的变化。
  flutter.TextStyle get textStyle =>
      StyleDependencyScope.maybeHostOf(_context)?.readTextStyleForBuild(_context as Element) ??
      const flutter.TextStyle();

  /// 选区颜色沿祖先逐项继承，未声明的颜色为 null。
  flutter.TextStyle get selectionStyle {
    final paint = StyleDependencyScope.maybeHostOf(_context)?.resolveSelectionPaint(reader: _context as Element);
    return flutter.TextStyle(backgroundColor: paint?.bgColor, color: paint?.color);
  }

  /// 读取祖先样式合并变体后的变量并订阅该键，未定义时返回 null。
  ///
  T? getVar<T extends Object>(Object key) {
    final value = StyleDependencyScope.readVariable(_context, key);
    if (value == null) return null;
    if (value is T) return value;

    // 处理一下 int -> double 类型，其它不匹配的类型将抛出异常
    if (T == double && value is int) return value.toDouble() as T;
    throw _VarTypeError(key, T, value.runtimeType);
  }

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

  bool _has(DivState state) {
    final access = StyleDependencyScope.maybeHostOf(_context);
    if (access == null) return false;
    return access.readStateForBuild(_context as Element, state);
  }
}

final class _VarTypeError extends TypeError {
  _VarTypeError(this.key, this.expected, this.actual);

  final Object key;
  final Type expected;
  final Type actual;

  @override
  String toString() => 'TypeError: 样式变量 "$key" 需要 $expected，实际为 $actual。请检查 Style.vars 中的声明。';
}
