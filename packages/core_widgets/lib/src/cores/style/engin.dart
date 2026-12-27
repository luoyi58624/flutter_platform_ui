import 'dart:ui' show Brightness;

import '../../../flutter_widgets.dart' show BuildContext;
import '../../styles/style/resolved.dart';
import '../../styles/style/style.dart';
import 'breakpoint.dart';
import 'spec.dart';

/// 将一份样式声明和当前输入解析为目标快照。不持有宿主、上下文或时钟。
///
/// 两个入口都只继承显式传入的 [ResolvedStyle]，不会向上寻找视图。
/// 结果不含布局测量值：百分比保留为比例，auto 由使用结果的布局算法决定。
abstract final class StyleEngin {
  /// 在构建期间解析。仅声明了明暗或断点变体（包括嵌套分支）时才向
  /// [context] 登记相应的环境依赖。引擎不会保存 [context]。
  static ResolvedStyle resolve(
    BuildContext context,
    Style? style, {
    ResolvedStyle? parent,
    bool selected = false,
    bool disabled = false,
    bool hovered = false,
    bool pressed = false,
    bool focused = false,
    bool focusWithin = false,
    bool focusVisible = false,
  }) => StyleSpec.resolve(
    style: style,
    parent: parent,
    state:
        StyleVariants.readEnvironmentStates(context, style) |
        _interaction(
          selected: selected,
          disabled: disabled,
          hovered: hovered,
          pressed: pressed,
          focused: focused,
          focusWithin: focusWithin,
          focusVisible: focusVisible,
        ),
  );

  /// 完全由调用方给出环境，不依赖 Widget 树。[breakpointWidth] 是断点
  /// 作用域的逻辑宽度，不是百分比尺寸的参照。各档位可同时命中。
  ///
  /// [disabled] 仅抑制悬停与按压样式，不替宿主取消输入或释放真实焦点。
  /// [focused] 包含 [focusWithin]，只有自身聚焦时 [focusVisible] 才生效。
  static ResolvedStyle resolveWith(
    Style? style, {
    required Brightness brightness,
    required double breakpointWidth,
    BreakpointData breakpoints = const .new(),
    ResolvedStyle? parent,
    bool selected = false,
    bool disabled = false,
    bool hovered = false,
    bool pressed = false,
    bool focused = false,
    bool focusWithin = false,
    bool focusVisible = false,
  }) {
    if (!breakpointWidth.isFinite || breakpointWidth < 0) {
      throw ArgumentError.value(breakpointWidth, 'breakpointWidth', '断点宽度必须是有限非负数');
    }
    final levels = breakpoints.match(breakpointWidth) << DivState.xs.index;
    final dark = brightness == .dark ? 1 << DivState.dark.index : 0;
    return StyleSpec.resolve(
      style: style,
      parent: parent,
      state:
          levels |
          dark |
          _interaction(
            selected: selected,
            disabled: disabled,
            hovered: hovered,
            pressed: pressed,
            focused: focused,
            focusWithin: focusWithin,
            focusVisible: focusVisible,
          ),
    );
  }

  /// 对齐组合宿主的状态事实，先消除冲突，再按声明的优先级求值。
  static int _interaction({
    required bool selected,
    required bool disabled,
    required bool hovered,
    required bool pressed,
    required bool focused,
    required bool focusWithin,
    required bool focusVisible,
  }) {
    var state = 0;
    if (selected) state |= 1 << DivState.selected.index;
    if (disabled) state |= 1 << DivState.disabled.index;
    if (hovered && !disabled) state |= 1 << DivState.hovered.index;
    if (pressed && !disabled) state |= 1 << DivState.pressed.index;
    if (focused || focusWithin) state |= 1 << DivState.focusWithin.index;
    if (focused) state |= 1 << DivState.focused.index;
    if (focused && focusVisible) state |= 1 << DivState.focusVisible.index;
    return state;
  }
}
