import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/painting.dart' as flutter show TextStyle;

import '../../../../flutter_widgets.dart';
import '../render/div.dart' show RenderDivStateAccess;
import 'dependency_scope.dart' show StyleDependencyScope;
import 'environment/theme_mode.dart' show ThemeModeProvider;
import 'state/state.dart' show DivState;
import '../../../styles/style/style.dart' show Style;

/// `Div.of(context)` 返回的只读样式视图，按读取的状态与变量订阅变化。
///
/// 运行时仍是原 [BuildContext]，不分配包装对象，也不缓存可能随换父改变的宿主。
/// 请通过 [StyleContext] 静态类型访问成员，而不是通过 `dynamic` 调用。
extension type StyleContext._(BuildContext _context) {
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
  /// 按 [double] 读取时允许 [int]，其他类型不匹配时抛出 [TypeError]。
  /// 同一次构建中可复用 `final style = Div.of(context)`，避免重复的 Debug 宿主检查，但不会缓存变量值。
  ///
  /// **重复读取对比**（Windows x64，Flutter 3.50.3，Debug/JIT）：
  /// 同一 [BuildContext] 重读已订阅的同一个键并取到 [int] 值，每批 10,000 次，按四轮批次中位数折算：
  ///
  /// * `InheritedWidget`：每次通过 `dependOnInheritedWidgetOfExactType` 订阅整表并查值，约 70–81 ns/次。
  /// * 复用 [StyleContext] 调用 `style.getVar`：约 91–99 ns/次。
  /// * 每次调用 `Div.of(context).getVar`：约 117–130 ns/次。
  /// * `InheritedModel.inheritFrom` 按键订阅并查表：约 141–171 ns/次。
  ///
  /// 见 `packages/benchmarks` 的 `VAR_CASE=reads`。不含首次订阅和重建，不代表 Release 耗时。
  T? getVar<T extends Object>(Object key) {
    final value = StyleDependencyScope.readVariable(_context, key);
    if (value == null) return null;
    if (value is T) return value;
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
    final mask = 1 << state.index;
    access.stateSource.dependOnBits(_context as Element, mask);
    return (access.internalStateBits & mask) != 0;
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

/// 视图内部读取样式上下文的入口，不从公共入口导出。
abstract final class StyleContextAccess {
  /// 将现有上下文视为样式读取入口，不查找宿主或登记依赖。
  @internal
  static StyleContext read(BuildContext context) => StyleContext._(context);

  /// 检查最近视图是否存在，不登记依赖。
  @internal
  static bool isAvailable(BuildContext context) => StyleDependencyScope.maybeHostOf(context) != null;
}
