import 'dart:ui' show Brightness;

import 'package:flutter/foundation.dart' show ValueChanged, internal;

import '../../../../../flutter_widgets.dart' show BuildContext;
import '../../../../foundation/benchmark_probe.dart';
import '../../../../styles/style/dimension.dart';
import '../../../../styles/style/resolved.dart';
import '../../../../styles/style/style.dart';
import '../breakpoint.dart';
import '../theme_mode.dart';
import 'bit_mask.dart';
import 'builder.dart';
import 'field_spec.dart';
import 'inherited_vars.dart';

part 'spec.dart';

/// 把 [Style]、父级继承值、环境和交互状态计算成一个 [ResolvedStyle]。
///
/// 一次求值用 [resolve]，没有 Widget 树时用 [resolveWith]。需要连续推送状态时，
/// 构造实例后读取 [value]，通过 [setStates] 或 [update] 更新，按需接上 [onChanged]。
/// 只继承显式给出的父快照。不保存 context，不接管手势、动画或布局；
/// 百分比仍为比例，auto 仍由布局决定。
final class StyleEngin {
  /// 立即求出初值。与 [update] 一样，应在能读取环境依赖的阶段调用。
  StyleEngin(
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
  }) {
    update(
      context,
      style,
      parent: parent,
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
  }

  /// 当前目标。构造时即有值；重复读取不会触发计算。
  ResolvedStyle get value => _value!;
  ResolvedStyle? _value;

  /// 结果改变时，在 [value] 发布后同步调用。赋值不会回放初值，解绑时置空。
  /// 回调中多次写入会合并为下一轮更新，不会递归通知。
  ValueChanged<ResolvedStyle>? onChanged;

  /// 受控选中状态，禁用不会取消选中。
  bool get selected => (_latest.states & (1 << DivState.selected.index)) != 0;

  /// 只改变选中状态。需要同时改变多项时使用 [setStates]。
  set selected(bool value) => setStates(selected: value);

  /// 禁用时清空并拒收悬停和按压反馈。真实手势和焦点仍由调用方管理。
  bool get disabled => (_latest.states & (1 << DivState.disabled.index)) != 0;

  /// 重新启用后等待新输入，不恢复禁用前的指针反馈。
  set disabled(bool value) => setStates(disabled: value);

  /// 显式传入的父快照。未指定时为根节点。
  ResolvedStyle? get parent => _latest.parent;

  /// 推送父级当前帧，不重新读环境。置空则断开继承。
  set parent(ResolvedStyle? value) {
    final input = _latest;
    if (identical(input.parent, value)) return;
    _commit((style: input.style, parent: value, states: input.states, inheritTheme: input.inheritTheme));
  }

  /// 仅替换给出的状态，一批至多求值一次。即使当前声明不使用某个状态，
  /// 它也会保留到换声明时。聚焦隐含 focusWithin，失焦同时清空 focusVisible。
  void setStates({
    bool? selected,
    bool? disabled,
    bool? hovered,
    bool? pressed,
    bool? focused,
    bool? focusWithin,
    bool? focusVisible,
  }) {
    final input = _latest;
    final states = StyleVariants.mergeInteractionStates(
      previous: input.states,
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
    if (states != input.states) {
      _commit((style: input.style, parent: input.parent, states: states, inheritTheme: input.inheritTheme));
    }
  }

  /// 替换声明和父快照，并按新声明重读环境。省略 parent 表示根，省略的状态保留。
  ///
  /// 在构建或依赖变化时调用，即便 context 和声明的引用没有变化。普通交互用
  /// [setStates]，不需要在事件回调里重新读取环境。
  void update(
    BuildContext context,
    Style? style, {
    ResolvedStyle? parent,
    bool? selected,
    bool? disabled,
    bool? hovered,
    bool? pressed,
    bool? focused,
    bool? focusWithin,
    bool? focusVisible,
  }) {
    final states = StyleVariants.mergeInteractionStates(
      previous: _latest.states & ~StyleVariants.environmentMask,
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
    _commit(_inputs(context, style, parent, states));
  }

  /// 在构建期间解析。有父快照时，局部主题可重选继承的变量表。
  /// 其余依赖按明暗和断点声明登记。引擎不会保存 [context]。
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
  }) {
    final states = StyleVariants.mergeInteractionStates(
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
    return evaluate(style: style, parent: parent, state: _active(_inputs(context, style, parent, states)));
  }

  /// 独立引擎没有 Div 父链。未指定局部主题且无需自行解析 onDark 时，
  /// 后续通过 parent 推送的新快照仍要带动选表，不能把未登记明暗误解成亮色。
  static _Inputs _inputs(BuildContext context, Style? style, ResolvedStyle? parent, int states) {
    final environment = StyleVariants.readEnvironmentStates(context, style);
    final ownTheme = (StyleVariants.variantStatesMaskOf(style) & StyleVariants.darkMask) != 0;
    final mode = !ownTheme && parent != null ? ThemeModeProvider.maybeOf(context)?.brightness : null;
    return (
      style: style,
      parent: parent,
      states: states | environment | (mode == .dark ? StyleVariants.darkMask : 0),
      inheritTheme: !ownTheme && mode == null,
    );
  }

  static int _active(_Inputs input) {
    final states = StyleVariants.activeStates(input.states);
    return input.inheritTheme && input.parent?.themeVars.isDark == true ? states | StyleVariants.darkMask : states;
  }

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
    final states = StyleVariants.mergeInteractionStates(
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
    return evaluate(style: style, parent: parent, state: levels | dark | StyleVariants.activeStates(states));
  }

  /// 唯一的级联入口。组合宿主已在构建阶段读好环境，等父值确定后直接走这里，
  /// 不再创建常驻实例。先继承，再写入基础层和命中的变体，最后稳定变量表。
  @internal
  static ResolvedStyle evaluate({
    required Style? style,
    required ResolvedStyle? parent,
    required int state,
    Map<Object, Object>? previousVars,
  }) {
    assert(++BenchmarkProbe.cascadeTickCount > 0);
    final defaults =
        (previousVars == null ||
            identical(previousVars, ThemeVars.empty) ||
            identical(previousVars, InheritedVars.empty)) &&
        ResolvedStyleBuilder.inheritsDefaults(parent);
    if (style == null && defaults) return .initial;

    final plain = style == null || StyleVariants.isPlain(style);
    final selection = plain ? null : StyleVariants.selectionOf(style, state);
    final local = ResolvedStyle.localValues(
      options: style?.options,
      textOptions: style?.textOptions,
      userSelect: style?.userSelect,
      selectionColor: selection?.color,
      selectionBackgroundColor: selection?.bgColor,
    );
    if (defaults && plain && style != null && style.vars == null && local == null) {
      // 直接读取静态声明，不必为单次求值登记 StyleSpec。
      return StyleSpec._readDefaults(style);
    }
    final isDark = (state & StyleVariants.darkMask) != 0;
    final builder = ResolvedStyleBuilder.fromParent(parent, local: local, isDark: isDark);
    if (style != null) {
      builder.mergeVars(style.vars);
      StyleSpec.of(style)._apply(builder);
    }
    if (!plain) {
      for (final (variant, darkOnly) in StyleVariants.cascadeVariantsOf(style, state)) {
        builder.mergeVars(variant.vars, darkOnly: darkOnly);
        if (!darkOnly || isDark) StyleSpec.of(variant)._apply(builder);
      }
    }
    if (previousVars != null) builder.stabilizeVars(previousVars);
    return builder.build();
  }

  _Inputs _current = (style: null, parent: null, states: 0, inheritTheme: true);
  // 只在通知期间非空。重入的增量操作以最近一次写入为基准，包含显式清空的父值。
  _Inputs? _pending;
  _Inputs get _latest => _pending ?? _current;

  /// 先算成功再提交整组输入，防止错误声明或非法的激活分支污染上次有效值。
  void _commit(_Inputs next) {
    if (_pending != null) {
      _pending = next;
      return;
    }
    while (true) {
      final previous = _value;
      final active = _active(next);
      final recalculate =
          previous == null ||
          !identical(next.style, _current.style) ||
          (!identical(next.parent, _current.parent) &&
              (_current.parent ?? ResolvedStyle.initial).inheritedValuesDiffer(next.parent ?? ResolvedStyle.initial)) ||
          StyleVariants.matchesDiffer(next.style, _active(_current), active);
      final result = recalculate
          ? evaluate(style: next.style, parent: next.parent, state: active, previousVars: previous?.themeVars)
          : previous;
      final unchanged = previous == result;
      _current = next;
      if (unchanged) return;
      _value = result;
      final listener = onChanged;
      if (previous == null || listener == null) return;
      _pending = next;
      try {
        listener(result);
        next = _pending!;
      } finally {
        _pending = null;
      }
    }
  }
}

/// 仅持续更新的实例持有；环境已转换为状态位，不持有 BuildContext。
typedef _Inputs = ({Style? style, ResolvedStyle? parent, int states, bool inheritTheme});
