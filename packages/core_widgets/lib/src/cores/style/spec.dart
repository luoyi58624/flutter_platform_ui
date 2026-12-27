import '../../foundation/benchmark_probe.dart';
import '../../styles/style/resolved.dart';
import '../../styles/style/style.dart';
import 'bit_mask.dart';
import 'builder.dart';
import 'field_spec.dart';
import 'inherited_vars.dart';

/// 单层声明的稀疏字段表与位图，挂载和后续级联共用。
final class StyleSpec {
  /// 编译当前层非空声明。
  StyleSpec(Style style) {
    StyleVariants.validateConfiguration(style);
    // 逐行新建的声明也只走索引表，不为每个候选字段创建 MapEntry。
    for (final field in TransitionField.values) {
      final value = FieldSpecs.of(field).declaration(style);
      if (value == null) continue;
      declarations.add((field, value));
    }
  }

  /// 级联、入场过渡和关键帧都顺序消费非空声明，无需按键查找。
  final declarations = <(TransitionField, Object)>[];

  /// 只有继承剪枝或动画覆盖需要位图，普通首挂只消费声明表。
  late final FieldMask declaredMask = FieldSpecs.maskOf(declarations.map((entry) => entry.$1));

  static final _specs = Expando<StyleSpec>();
  static StyleSpec of(Style style) => _specs[style] ??= StyleSpec(style);

  /// 按当前状态与继承样式解析字段。
  static ResolvedStyle resolve({
    required Style? style,
    required ResolvedStyle? parent,
    required int state,
    InheritedVars? previousVars,
  }) {
    assert(++BenchmarkProbe.cascadeTickCount > 0);
    final selection = StyleVariants.selectionOf(style, state);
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
    void apply(Style style) {
      builder.mergeVars(style.vars);
      for (final (field, value) in of(style).declarations) {
        FieldSpecs.of(field).write(builder, value);
      }
    }

    if (style != null) {
      apply(style);
      for (final variant in StyleVariants.activeVariantsOf(style, state)) {
        apply(variant);
      }
    }
    if (previousVars != null) builder.stabilizeVars(previousVars);
    return builder.build();
  }

  /// 当前层显式声明的继承字段，供后代传播时截断。
  static FieldMask explicitInheritedMask(Style? style) =>
      style == null ? .empty : .and(of(style).declaredMask, inheritedFieldsMask);

  /// 当前激活变体覆写的字段；祖先主题采样不能覆盖这些声明。
  static FieldMask activeVariantDeclaredMask(Style? style, int stateBits) {
    if (style == null) return FieldMask.empty;
    var declared = FieldMask.empty;
    for (final variant in StyleVariants.activeVariantsOf(style, stateBits)) {
      declared = FieldMask.or(declared, of(variant).declaredMask);
    }
    return declared;
  }
}
