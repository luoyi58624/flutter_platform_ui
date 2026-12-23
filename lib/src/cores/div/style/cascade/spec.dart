import '../internal/bit_mask.dart';
import '../internal/field_spec.dart';
import '../state/state.dart';

import '../style.dart';

/// 单层声明的稀疏字段表与位图，挂载和后续级联共用。
final class StyleSpec {
  /// 编译当前层非空声明。
  StyleSpec(ElStyle style) {
    validateConfiguration(style);
    for (final entry in fieldSpecs.entries) {
      final value = entry.value.declaration(style);
      if (value == null) continue;
      values[entry.key] = value;
      declaredMask = FieldMask.setBit(declaredMask, entry.key.index);
    }
  }

  /// 按字段保存声明原值。
  final values = <ElTransitionField, Object?>{};

  /// 当前层显式声明的字段位图。
  FieldMask declaredMask = FieldMask.empty;

  static final _specs = Expando<StyleSpec>();
  static StyleSpec of(ElStyle style) => _specs[style] ??= StyleSpec(style);

  static final _validatedConfigurations = Expando<bool>('elStyleConfiguration');
  static final _validatedVariants = Expando<bool>('elStyleVariantConfiguration');

  /// 校验高级配置只出现在基础声明，所有变体分支在使用前统一检查。
  static void validateConfiguration(ElStyle style, {bool variant = false}) {
    if (variant && style.options != null) {
      throw ArgumentError('ElStyle.options 只能配置在基础样式，不能用于状态、断点、选区、starting 或关键帧变体。');
    }
    if (variant && style.textOptions != null) {
      throw ArgumentError('ElStyle.textOptions 只能配置在基础样式，不能用于状态、断点、选区、starting 或关键帧变体。');
    }
    final cache = variant ? _validatedVariants : _validatedConfigurations;
    if (cache[style] == true) return;
    for (final (read, _) in selfVariantEntries) {
      final nested = read(style);
      if (nested != null) validateConfiguration(nested, variant: true);
    }
    final selection = style.onSelection;
    if (selection != null) validateConfiguration(selection, variant: true);
    final starting = style.starting;
    if (starting != null) validateConfiguration(starting, variant: true);
    for (final animation in style.animation ?? const <ElAnimation>[]) {
      for (final frame in animation.keyframes.values) {
        validateConfiguration(frame, variant: true);
      }
    }
    cache[style] = true;
  }

  static final Expando<_VariantScan> _scans = Expando<_VariantScan>('elStyleVariants');

  static _VariantScan _scan(ElStyle style) {
    validateConfiguration(style);
    final cached = _scans[style];
    if (cached != null) return cached;
    final result = _VariantScan()
      ..transitions = style.transition != null
      ..animations = style.animation != null;
    // index=-1 先展开根声明，再按层处理追加项，保留同层的父节点与状态声明顺序。
    for (var index = -1; index < result.variants.length; index++) {
      final (current, conditions, depth) = index < 0 ? (style, 0, 0) : result.variants[index];
      assert(depth < 8, 'ElStyle 嵌套变体不能超过八层。');
      for (final (read, state) in selfVariantEntries) {
        final variant = read(current);
        if (variant == null) continue;
        result.states |= 1 << state.index;
        result.transitions |= variant.transition != null;
        result.animations |= variant.animation != null;
        result.vars |= variant.vars?.isNotEmpty ?? false;
        final mask = conditions | (1 << state.index);
        result.variants.add((variant, mask, depth + 1));
      }
    }

    _scans[style] = result;
    return result;
  }

  /// 整棵变体树需要跟踪的状态位。
  static int variantStatesMaskOf(ElStyle? style) => style == null ? 0 : _scan(style).states;

  /// 顶层声明或状态变体是否可能配置过渡。
  static bool mayDeclareTransitionsOf(ElStyle? style) => style != null && _scan(style).transitions;

  /// 顶层声明或状态变体是否可能配置关键帧动画。
  static bool mayDeclareAnimationsOf(ElStyle? style) => style != null && _scan(style).animations;

  /// 变体树声明变量时，继承更新回退完整级联以保留变体贡献。
  static bool hasVariantVarsOf(ElStyle? style) => style != null && _scan(style).vars;

  /// 当前激活变体覆写的字段；祖先主题采样不能覆盖这些声明。
  static FieldMask activeVariantDeclaredMask(ElStyle? style, int stateBits) {
    if (style == null) return FieldMask.empty;
    var declared = FieldMask.empty;
    for (final variant in activeVariantsOf(style, stateBits)) {
      declared = FieldMask.or(declared, of(variant).declaredMask);
    }
    return declared;
  }

  /// 返回完整命中的状态组合，组合越具体优先级越高，同层遵循状态声明顺序。
  static Iterable<ElStyle> activeVariantsOf(ElStyle style, int stateBits) sync* {
    final scan = _scan(style);
    if ((stateBits & scan.states) == 0) return;
    for (final (variant, conditions, _) in scan.variants) {
      if ((stateBits & conditions) == conditions) yield variant;
    }
  }
}

/// 状态优先级从低到高；所有变体扫描与属性级联共用此表。
final List<(ElStyle? Function(ElStyle), ViewState)> selfVariantEntries = [
  ((s) => s.xs, ViewState.xs),
  ((s) => s.sm, ViewState.sm),
  ((s) => s.md, ViewState.md),
  ((s) => s.lg, ViewState.lg),
  ((s) => s.xl, ViewState.xl),
  ((s) => s.onHover, ViewState.hovered),
  ((s) => s.onTap, ViewState.pressed),
  ((s) => s.onFocusWithin, ViewState.focusWithin),
  ((s) => s.onFocus, ViewState.focused),
  ((s) => s.onFocusVisible, ViewState.focusVisible),
  ((s) => s.onSelected, ViewState.selected),
  ((s) => s.onDark, ViewState.dark),
  ((s) => s.onDisabled, ViewState.disabled),
];

class _VariantScan {
  int states = 0;
  bool transitions = false;
  bool animations = false;
  bool vars = false;
  final variants = <(ElStyle, int, int)>[];
}
