import '../internal/bit_mask.dart';
import '../internal/field_spec.dart';
import '../state/state.dart';

import '../../../../styles/style/style.dart';

/// 单层声明的稀疏字段表与位图，挂载和后续级联共用。
final class StyleSpec {
  /// 编译当前层非空声明。
  StyleSpec(Style style) {
    validateConfiguration(style);
    for (final entry in fieldSpecs.entries) {
      final value = entry.value.declaration(style);
      if (value == null) continue;
      values[entry.key] = value;
      declaredMask = FieldMask.setBit(declaredMask, entry.key.index);
    }
  }

  /// 按字段保存声明原值。
  final values = <TransitionField, Object?>{};

  /// 当前层显式声明的字段位图。
  FieldMask declaredMask = FieldMask.empty;

  static final _specs = Expando<StyleSpec>();
  static StyleSpec of(Style style) => _specs[style] ??= StyleSpec(style);

  static final _validatedConfigurations = Expando<bool>('elStyleConfiguration');
  static final _validatedVariants = Expando<bool>('elStyleVariantConfiguration');

  /// 校验高级配置只出现在基础声明，所有变体分支在使用前统一检查。
  static void validateConfiguration(Style style, {bool variant = false}) {
    if (variant && style.options != null) {
      throw ArgumentError('Style.options 只能配置在基础样式，不能用于状态、断点、选区、starting 或关键帧变体。');
    }
    if (variant && style.textOptions != null) {
      throw ArgumentError('Style.textOptions 只能配置在基础样式，不能用于状态、断点、选区、starting 或关键帧变体。');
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
    for (final animation in style.animation ?? const <Animation>[]) {
      for (final frame in animation.keyframes.values) {
        validateConfiguration(frame, variant: true);
      }
    }
    cache[style] = true;
  }

  static final Expando<_VariantScan> _scans = Expando<_VariantScan>('elStyleVariants');

  static _VariantScan _scan(Style style) {
    validateConfiguration(style);
    final cached = _scans[style];
    if (cached != null) return cached;
    final result = _VariantScan()
      ..transitions = style.transition != null
      ..animations = style.animation != null;
    // index=-1 先展开根声明，再按层处理追加项，保留同层的父节点与状态声明顺序。
    for (var index = -1; index < result.variants.length; index++) {
      final (current, conditions, depth) = index < 0 ? (style, 0, 0) : result.variants[index];
      assert(depth < 8, 'Style 嵌套变体不能超过八层。');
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
  static int variantStatesMaskOf(Style? style) => style == null ? 0 : _scan(style).states;

  /// 顶层声明或状态变体是否可能配置过渡。
  static bool mayDeclareTransitionsOf(Style? style) => style != null && _scan(style).transitions;

  /// 顶层声明或状态变体是否可能配置关键帧动画。
  static bool mayDeclareAnimationsOf(Style? style) => style != null && _scan(style).animations;

  /// 变体树声明变量时，继承更新回退完整级联以保留变体贡献。
  static bool hasVariantVarsOf(Style? style) => style != null && _scan(style).vars;

  /// 当前激活变体覆写的字段；祖先主题采样不能覆盖这些声明。
  static FieldMask activeVariantDeclaredMask(Style? style, int stateBits) {
    if (style == null) return FieldMask.empty;
    var declared = FieldMask.empty;
    for (final variant in activeVariantsOf(style, stateBits)) {
      declared = FieldMask.or(declared, of(variant).declaredMask);
    }
    return declared;
  }

  /// 返回完整命中的状态组合，组合越具体优先级越高，同层遵循状态声明顺序。
  static Iterable<Style> activeVariantsOf(Style style, int stateBits) sync* {
    final scan = _scan(style);
    if ((stateBits & scan.states) == 0) return;
    for (final (variant, conditions, _) in scan.variants) {
      if ((stateBits & conditions) == conditions) yield variant;
    }
  }
}

/// 状态优先级从低到高；所有变体扫描与属性级联共用此表。
final List<(Style? Function(Style), DivState)> selfVariantEntries = [
  ((s) => s.xs, DivState.xs),
  ((s) => s.sm, DivState.sm),
  ((s) => s.md, DivState.md),
  ((s) => s.lg, DivState.lg),
  ((s) => s.xl, DivState.xl),
  ((s) => s.onHover, DivState.hovered),
  ((s) => s.onTap, DivState.pressed),
  ((s) => s.onFocusWithin, DivState.focusWithin),
  ((s) => s.onFocus, DivState.focused),
  ((s) => s.onFocusVisible, DivState.focusVisible),
  ((s) => s.onSelected, DivState.selected),
  ((s) => s.onDark, DivState.dark),
  ((s) => s.onDisabled, DivState.disabled),
];

class _VariantScan {
  int states = 0;
  bool transitions = false;
  bool animations = false;
  bool vars = false;
  final variants = <(Style, int, int)>[];
}
