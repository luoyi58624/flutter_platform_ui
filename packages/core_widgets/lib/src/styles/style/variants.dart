part of 'style.dart';

/// 引擎与组件渲染共用的状态位序。
enum DivState {
  /// 鼠标悬停。
  hovered,

  /// 指针或键盘的按压反馈。
  pressed,

  /// 节点自身拥有焦点。
  focused,

  /// 节点自身或后代拥有焦点。
  focusWithin,

  /// 禁用。
  disabled,

  /// 暗色模式。
  dark,

  /// 响应式断点：当前是否处于极小布局（<=320）。
  xs,

  /// 响应式断点：当前是否处于移动端布局（<=640）。
  sm,

  /// 响应式断点：当前是否处于平板布局（<=1024）。
  md,

  /// 响应式断点：当前是否处于桌面布局（<=1920）。
  lg,

  /// 响应式断点：当前是否处于超大桌面布局（<=2560）。
  xl,

  /// 节点自身拥有焦点且所属 View 已通过导航键开启焦点指示。
  /// 指针按下收起；程序聚焦、窗口恢复和普通文字输入不自行开启。
  ///
  /// 优先级紧邻 [focused] 之上（各链插槽定义）；bit 位在尾部只为保位稳定。
  focusVisible,

  /// 调用方控制的组件选中态，追加在末尾以保留既有状态位序。
  selected,
}

/// 声明树的状态依赖和优先级。只记录可命中的路径，不持有状态源、环境或订阅。
@internal
final class StyleVariants {
  StyleVariants._();

  /// 主题和断点占用的状态位。断点位与 [DivState.xs] 到 [DivState.xl] 同序。
  static final int darkMask = 1 << DivState.dark.index;
  static final int environmentMask = darkMask | (BreakpointProvider.allBits << DivState.xs.index);

  /// 局部主题边界即使没有自己的 onDark，也要为继承来的变量选择明暗。
  static int readEnvironmentStates(BuildContext context, Style? style, {bool readBrightness = false}) {
    assert(DivState.xl.index - DivState.xs.index == 4);
    final mask = variantStatesMaskOf(style) | (readBrightness ? darkMask : 0);
    if ((mask & environmentMask) == 0) return 0;
    var states = (mask & darkMask) != 0 && ThemeModeProvider.isDark(context) ? darkMask : 0;
    final levels = (mask >> DivState.xs.index) & BreakpointProvider.allBits;
    if (levels != 0) states |= BreakpointProvider.matchOf(context, levels) << DivState.xs.index;
    return states;
  }

  /// 保存独立的子树焦点事实，不把自身聚焦推导出的 within 写回输入。
  static int activeStates(int states) =>
      (states & (1 << DivState.focused.index)) == 0 ? states : states | (1 << DivState.focusWithin.index);

  /// 补丁只替换给出的位。清掉互斥反馈，避免重新启用或聚焦时复活旧状态。
  static int mergeInteractionStates({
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

  /// 声明树是否通过焦点变体显式要求当前节点可聚焦。
  static bool hasFocusableVariantOf(Style? style) =>
      (variantStatesMaskOf(style) & ((1 << DivState.focused.index) | (1 << DivState.focusVisible.index))) != 0;

  /// 同一声明可以先作为根使用，再作为变体出现；根的扫描结果不能豁免当前层。
  static void _checkVariantOptions(Style style) {
    if (style.options != null) {
      throw ArgumentError('Style.options 只能配置在基础样式，不能用于状态、断点、选区、starting 或关键帧变体。');
    }
    if (style.textOptions != null) {
      throw ArgumentError('Style.textOptions 只能配置在基础样式，不能用于状态、断点、选区、starting 或关键帧变体。');
    }
  }

  /// 不参与状态匹配的分支只校验，不为它们额外建立路径表。
  static void validateVariant(Style style) {
    _checkVariantOptions(style);
    if (isPlain(style) || _scans[style] != null) return;
    for (final (read, _) in _priority) {
      final nested = read(style);
      if (nested != null) validateVariant(nested);
    }
    _checkAuxiliaryBranches(style);
  }

  static void _checkAuxiliaryBranches(Style style) {
    final selection = style.onSelection;
    if (selection != null) validateVariant(selection);
    final starting = style.starting;
    if (starting != null) validateVariant(starting);
    for (final animation in style.animation ?? const <Animation>[]) {
      for (final frame in animation.keyframes.values) {
        validateVariant(frame);
      }
    }
  }

  static final Expando<StyleVariants> _scans = Expando<StyleVariants>('elStyleVariants');

  // 绝大多数声明没有变体、时序或选区。直接复用空扫描，不建路径表或写入弱缓存。
  static final _empty = StyleVariants._();

  /// 只有基础层的声明可跳过扫描。派生类可覆写 getter，仍按实际字段求值。
  static bool isPlain(Style style) => style.runtimeType == Style && style._plain;

  static StyleVariants _scan(Style style) {
    if (isPlain(style)) return _empty;
    final cached = _scans[style];
    if (cached != null) return cached;
    final result = StyleVariants._()
      .._selection = style.onSelection != null
      .._transitions = style.transition != null
      .._animations = style.animation != null;
    // index=-1 先展开根声明，再按层处理追加项，保留同层的父节点与状态声明顺序。
    for (var index = -1; index < result._variants.length; index++) {
      final (current, conditions, depth) = index < 0 ? (style, 0, 0) : result._variants[index];
      if (depth >= 8) throw ArgumentError('Style 嵌套变体不能超过八层（包括基础声明）。');
      // 未命中的分支也在本次扫描中校验。全部成功后才能发布路径表。
      if (index >= 0) _checkVariantOptions(current);
      if (isPlain(current)) continue;
      _checkAuxiliaryBranches(current);
      for (final (read, state) in _priority) {
        final variant = read(current);
        if (variant == null) continue;
        result._states |= 1 << state.index;
        result._transitions |= variant.transition != null;
        result._animations |= variant.animation != null;
        result._vars |= variant.vars?.isNotEmpty ?? false;
        result._selection |= variant.onSelection != null;
        final mask = conditions | (1 << state.index);
        result._variants.add((variant, mask, depth + 1));
      }
    }

    _scans[style] = result;
    return result;
  }

  /// 整棵变体树需要跟踪的状态位。
  static int variantStatesMaskOf(Style? style) => style == null ? 0 : _scan(style)._states;

  /// 需求位决定是否跟踪输入，完整路径决定是否重新求值。
  /// 例如只声明 onSelected.onHover 时，未选中也要记住 hover，但不用重算。
  static bool matchesDiffer(Style? style, int before, int after) {
    if (before == after) return false;
    if (((before ^ after) & darkMask) != 0) return true;
    if (style == null) return false;
    final scan = _scan(style);
    if (((before ^ after) & scan._states) == 0) return false;
    for (final (variant, path, _) in scan._variants) {
      if (((before & path) == path) != ((after & path) == path)) return true;
      // 亮色下也要响应 onDark.onHover.vars 等路径中非明暗条件的变化。
      if ((path & darkMask) != 0 && variant.vars != null) {
        final conditions = path & ~darkMask;
        if (((before & conditions) == conditions) != ((after & conditions) == conditions)) return true;
      }
    }
    return false;
  }

  /// 顶层声明或状态变体是否可能配置过渡。
  static bool mayDeclareTransitionsOf(Style? style) => style != null && _scan(style)._transitions;

  /// 顶层声明或状态变体是否可能配置关键帧动画。
  static bool mayDeclareAnimationsOf(Style? style) => style != null && _scan(style)._animations;

  /// 变体树声明变量时，继承更新回退完整级联以保留变体贡献。
  static bool hasVariantVarsOf(Style? style) => style != null && _scan(style)._vars;

  /// 选区保留原有的深度优先覆盖，与普通声明的按层覆盖不同。只提取两种颜色。
  static ({Color? color, Color? bgColor})? selectionOf(Style? style, int states) {
    if (style == null || !_scan(style)._selection) return null;
    Color? color, background;
    void visit(Style current) {
      final selection = current.onSelection;
      color = selection?.color ?? color;
      background = selection?.bgColor ?? background;
      if (states == 0) return;
      for (final (read, state) in _priority) {
        if ((states & (1 << state.index)) == 0) continue;
        final child = read(current);
        if (child != null) visit(child);
      }
    }

    visit(style);
    return color == null && background == null ? null : (color: color, bgColor: background);
  }

  /// 返回完整命中的状态组合，组合越具体优先级越高，同层遵循状态声明顺序。
  static Iterable<Style> activeVariantsOf(Style style, int stateBits) {
    final scan = _scan(style);
    return (stateBits & scan._states) == 0 ? const <Style>[] : scan._matching(stateBits);
  }

  /// 按同一优先级遍历两套主题。去掉明暗条件后仍须命中全部交互和断点条件。
  /// 路径包含 onDark 时只向暗表写变量，普通字段则仍取决于真实明暗。
  static Iterable<(Style, bool darkOnly)> cascadeVariantsOf(Style style, int stateBits) sync* {
    final both = stateBits | darkMask;
    for (final (variant, path, _) in _scan(style)._variants) {
      if ((both & path) == path) yield (variant, (path & darkMask) != 0);
    }
  }

  /// 状态优先级从低到高；所有变体扫描与属性级联共用此表。
  static final List<(Style? Function(Style), DivState)> _priority = [
    ((s) => s.xs, .xs),
    ((s) => s.sm, .sm),
    ((s) => s.md, .md),
    ((s) => s.lg, .lg),
    ((s) => s.xl, .xl),
    ((s) => s.onHover, .hovered),
    ((s) => s.onTap, .pressed),
    ((s) => s.onFocusWithin, .focusWithin),
    ((s) => s.onFocus, .focused),
    ((s) => s.onFocusVisible, .focusVisible),
    ((s) => s.onSelected, .selected),
    ((s) => s.onDark, .dark),
    ((s) => s.onDisabled, .disabled),
  ];

  bool _selection = false;
  int _states = 0;
  bool _transitions = false;
  bool _animations = false;
  bool _vars = false;
  final _variants = <(Style, int, int)>[];

  /// 沿预扫描的优先级顺序，只应用满足全部祖先条件的变体。
  Iterable<Style> _matching(int stateBits) sync* {
    for (final (variant, conditions, _) in _variants) {
      if ((stateBits & conditions) == conditions) yield variant;
    }
  }
}
