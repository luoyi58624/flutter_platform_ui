import '../../../../styles/style/resolved.dart';
import '../../../../styles/style/style.dart';
import '../internal/bit_mask.dart';
import '../internal/field_spec.dart';
import '../resolved/builder.dart';
import '../resolved/inherited_vars.dart';
import '../state/state.dart' show DivState;
import 'spec.dart';

/// 按优先级应用声明，构建本节点的样式。
/// 未覆写的继承字段组直接借用父级引用，声明按后写覆盖前写处理。
class StyleResolver {
  const StyleResolver._();

  /// 按当前状态与继承样式解析字段。
  static ResolvedStyle resolve({
    required Style? style,
    required ResolvedStyle? parent,
    required int state,
    InheritedVars? previousVars,
  }) {
    final builder = ResolvedStyleBuilder.fromParent(parent);
    void apply(Style style) {
      builder.mergeVars(style.vars);
      for (final entry in StyleSpec.of(style).values.entries) {
        FieldSpecs.of(entry.key).write(builder, entry.value);
      }
    }

    if (style != null) {
      apply(style);
      if ((state & StyleSpec.variantStatesMaskOf(style)) != 0) {
        for (final variant in StyleSpec.activeVariantsOf(style, state)) {
          apply(variant);
        }
      }
    }
    if (previousVars != null) builder.stabilizeVars(previousVars);
    return builder.build();
  }

  /// 当前层显式声明的继承字段，供后代传播时截断。
  static FieldMask explicitInheritedMask(Style? style) =>
      style == null ? FieldMask.empty : FieldMask.and(StyleSpec.of(style).declaredMask, inheritedFieldsMask);

  /// 声明树是否通过焦点变体显式要求当前节点可聚焦。
  static bool hasFocusableVariantOf(Style? style) =>
      (StyleSpec.variantStatesMaskOf(style) & ((1 << DivState.focused.index) | (1 << DivState.focusVisible.index))) !=
      0;
}
