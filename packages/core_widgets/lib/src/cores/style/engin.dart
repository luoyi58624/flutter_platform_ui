import 'dart:ui' show Brightness;

import 'package:flutter/foundation.dart' show ValueChanged, internal;

import '../../../flutter_widgets.dart' show BuildContext;
import '../../foundation/benchmark_probe.dart';
import '../../styles/style/resolved.dart';
import '../../styles/style/style.dart';
import 'bit_mask.dart';
import 'breakpoint.dart';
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
    _commit((style: input.style, parent: value, states: input.states));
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
    final states = _interaction(
      previous: input.states,
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
    if (states != input.states) _commit((style: input.style, parent: input.parent, states: states));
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
    final environment = StyleVariants.readEnvironmentStates(context, style);
    final states = _interaction(
      previous: _latest.states & ~StyleVariants.environmentMask,
      selected: selected,
      disabled: disabled,
      hovered: hovered,
      pressed: pressed,
      focused: focused,
      focusWithin: focusWithin,
      focusVisible: focusVisible,
    );
    _commit((style: style, parent: parent, states: environment | states));
  }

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
  }) => evaluate(
    style: style,
    parent: parent,
    state:
        StyleVariants.readEnvironmentStates(context, style) |
        _active(
          _interaction(
            selected: selected,
            disabled: disabled,
            hovered: hovered,
            pressed: pressed,
            focused: focused,
            focusWithin: focusWithin,
            focusVisible: focusVisible,
          ),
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
    return evaluate(
      style: style,
      parent: parent,
      state:
          levels |
          dark |
          _active(
            _interaction(
              selected: selected,
              disabled: disabled,
              hovered: hovered,
              pressed: pressed,
              focused: focused,
              focusWithin: focusWithin,
              focusVisible: focusVisible,
            ),
          ),
    );
  }

  /// 唯一的级联入口。组合宿主已在构建阶段读好环境，等父值确定后直接走这里，
  /// 不再创建常驻实例。先继承，再写入基础层和命中的变体，最后稳定变量表。
  @internal
  static ResolvedStyle evaluate({
    required Style? style,
    required ResolvedStyle? parent,
    required int state,
    InheritedVars? previousVars,
  }) {
    assert(++BenchmarkProbe.cascadeTickCount > 0);
    final defaults =
        (previousVars == null || identical(previousVars, InheritedVars.empty)) &&
        ResolvedStyleBuilder.inheritsDefaults(parent);
    if (style == null && defaults) return .initial;

    final spec = style == null ? null : StyleSpec.of(style);
    final cached = defaults ? spec?._defaults : null;
    if (cached != null) return cached;

    final plain = style == null || StyleVariants.isPlain(style);
    final selection = plain ? null : StyleVariants.selectionOf(style, state);
    final builder = ResolvedStyleBuilder.fromParent(
      parent,
      local: ResolvedStyle.localValues(
        options: style?.options,
        textOptions: style?.textOptions,
        userSelect: style?.userSelect,
        selectionColor: selection?.color,
        selectionBackgroundColor: selection?.bgColor,
      ),
    );
    if (style != null) {
      spec!._apply(style, builder);
      if (!plain) {
        for (final variant in StyleVariants.activeVariantsOf(style, state)) {
          StyleSpec.of(variant)._apply(variant, builder);
        }
      }
    }
    if (previousVars != null) builder.stabilizeVars(previousVars);
    final value = builder.build();
    if (defaults && plain && style != null && style.vars == null) spec!._defaults = value;
    return value;
  }

  _Inputs _current = (style: null, parent: null, states: 0);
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
      final active = _active(next.states);
      final changed = active ^ _active(_current.states);
      final recalculate =
          previous == null ||
          !identical(next.style, _current.style) ||
          (!identical(next.parent, _current.parent) &&
              (_current.parent ?? ResolvedStyle.initial).inheritedValuesDiffer(next.parent ?? ResolvedStyle.initial)) ||
          (changed != 0 && (changed & StyleVariants.variantStatesMaskOf(next.style)) != 0);
      final result = recalculate
          ? evaluate(style: next.style, parent: next.parent, state: active, previousVars: previous?.inheritedVars)
          : previous;
      _current = next;
      if (previous == result) return;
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

  /// 保存独立的子树焦点事实，不把自身聚焦推导出的 within 写回输入。
  static int _active(int states) =>
      (states & (1 << DivState.focused.index)) == 0 ? states : states | (1 << DivState.focusWithin.index);

  /// 补丁只替换给出的位。清掉互斥反馈，避免重新启用或聚焦时复活旧状态。
  static int _interaction({
    int previous = 0,
    bool? selected,
    bool? disabled,
    bool? hovered,
    bool? pressed,
    bool? focused,
    bool? focusWithin,
    bool? focusVisible,
  }) {
    int set(int bits, DivState state, bool? value) {
      if (value == null) return bits;
      final mask = 1 << state.index;
      return value ? bits | mask : bits & ~mask;
    }

    var bits = set(previous, .selected, selected);
    bits = set(bits, .disabled, disabled);
    bits = set(bits, .hovered, hovered);
    bits = set(bits, .pressed, pressed);
    bits = set(bits, .focused, focused);
    bits = set(bits, .focusWithin, focusWithin);
    bits = set(bits, .focusVisible, focusVisible);
    if ((bits & (1 << DivState.disabled.index)) != 0) {
      bits &= ~((1 << DivState.hovered.index) | (1 << DivState.pressed.index));
    }
    if ((bits & (1 << DivState.focused.index)) == 0) bits &= ~(1 << DivState.focusVisible.index);
    return bits;
  }
}

/// 仅持续更新的实例持有；环境已转换为状态位，不持有 BuildContext。
typedef _Inputs = ({Style? style, ResolvedStyle? parent, int states});
