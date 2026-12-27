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

  // 只存从默认继承输入算出的纯声明结果。跟随声明身份回收，没有最近父级或宿主槽。
  ResolvedStyle? _defaults;

  /// 基础层和变体使用同一份稀疏写入逻辑。
  void _apply(Style layer, ResolvedStyleBuilder builder) {
    builder.mergeVars(layer.vars);
    for (final (field, value) in declarations) {
      FieldSpecs.of(field).write(builder, value);
    }
  }

  /// 按当前状态与继承样式解析字段。
  static ResolvedStyle resolve({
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

    final spec = style == null ? null : of(style);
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
          of(variant)._apply(variant, builder);
        }
      }
    }
    if (previousVars != null) builder.stabilizeVars(previousVars);
    final value = builder.build();
    if (defaults && plain && style != null && style.vars == null) spec!._defaults = value;
    return value;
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
