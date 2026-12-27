part of 'engin.dart';

/// 单层声明的稀疏字段表与位图，挂载和后续级联共用。
@internal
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

  /// 相同的声明对象只编译一次；不同状态共享字段表，不共享求值输入。
  static StyleSpec of(Style style) => _specs[style] ??= StyleSpec(style);

  // 只存从默认继承输入算出的纯声明结果。跟随声明身份回收，没有最近父级或宿主槽。
  ResolvedStyle? _defaults;

  /// 基础层和变体使用同一份稀疏写入逻辑。
  void _apply(Style layer, ResolvedStyleBuilder builder) {
    builder.mergeVars(layer.vars);
    for (final (field, value) in declarations) {
      FieldSpecs.of(field).write(builder, value);
    }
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
