part of 'engin.dart';

/// 单层声明的稀疏字段表与位图，挂载和后续级联共用。
@internal
final class StyleSpec {
  /// 编译当前层非空声明。
  StyleSpec(Style style) {
    StyleVariants.validateConfiguration(style);
    // 一次读完当前层的属性。只收非空值，'auto' 必须保留以覆盖前面层级的宽度。
    // 按 TransitionField 顺序排，局部盒在末尾；复用整盒时可跳过该组。
    if (style.color case final v?) declarations.add((.color, v));
    if (style.fontSize case final v?) declarations.add((.fontSize, v));
    if (style.fontWeight case final v?) declarations.add((.fontWeight, v));
    if (style.fontStyle case final v?) declarations.add((.fontStyle, v));
    if (style.fontFamily case final v?) declarations.add((.fontFamily, v));
    if (style.lineHeight case final v?) declarations.add((.lineHeight, v));
    if (style.letterSpacing case final v?) declarations.add((.letterSpacing, v));
    if (style.wordSpacing case final v?) declarations.add((.wordSpacing, v));
    if (style.textAlign case final v?) declarations.add((.textAlign, v));
    if (style.textShadow case final v?) declarations.add((.textShadow, v));
    if (style.textDecorationLine case final v?) declarations.add((.textDecorationLine, v));
    if (style.textDecorationColor case final v?) declarations.add((.textDecorationColor, v));
    if (style.textDecorationStyle case final v?) declarations.add((.textDecorationStyle, v));
    if (style.textDecorationThickness case final v?) declarations.add((.textDecorationThickness, v));
    if (style.fontFamilyFallback case final v?) declarations.add((.fontFamilyFallback, v));
    if (style.fontFeatureSettings case final v?) declarations.add((.fontFeatureSettings, v));
    if (style.textBackgroundColor case final v?) declarations.add((.textBackgroundColor, v));
    if (style.softWrap case final v?) declarations.add((.softWrap, v));
    if (style.textOverflow case final v?) declarations.add((.textOverflow, v));
    if (style.maxLines case final v?) declarations.add((.maxLines, v));
    if (style.fontVariationSettings case final v?) declarations.add((.fontVariationSettings, v));
    if (style.direction case final v?) declarations.add((.direction, v));
    if (style.cursor case final v?) declarations.add((.cursor, v));
    if (style.pointerEvents case final v?) declarations.add((.pointerEvents, v));
    if (style.iconSize case final v?) declarations.add((.iconSize, v));
    if (style.iconColor case final v?) declarations.add((.iconColor, v));
    if (style.width case final v?) declarations.add((.width, v));
    if (style.height case final v?) declarations.add((.height, v));
    if (style.widthFactor case final v?) declarations.add((.widthFactor, v));
    if (style.heightFactor case final v?) declarations.add((.heightFactor, v));
    if (style.bgColor case final v?) declarations.add((.bgColor, v));
    if (style.padding case final v?) declarations.add((.padding, v));
    if (style.margin case final v?) declarations.add((.margin, v));
    if (style.alignment case final v?) declarations.add((.alignment, v));
    if (style.border case final v?) declarations.add((.border, v));
    if (style.borderRadius case final v?) declarations.add((.borderRadius, v));
    if (style.clipPath case final v?) declarations.add((.clipPath, v));
    if (style.boxShadow case final v?) declarations.add((.boxShadow, v));
    if (style.minWidth case final v?) declarations.add((.minWidth, v));
    if (style.maxWidth case final v?) declarations.add((.maxWidth, v));
    if (style.minHeight case final v?) declarations.add((.minHeight, v));
    if (style.maxHeight case final v?) declarations.add((.maxHeight, v));
    if (style.opacity case final v?) declarations.add((.opacity, v));
    if (style.transform case final v?) declarations.add((.transform, v));
    if (style.transformOrigin case final v?) declarations.add((.transformOrigin, v));
    if (style.clipBehavior case final v?) declarations.add((.clipBehavior, v));
    if (style.gradient case final v?) declarations.add((.gradient, v));
    if (style.backgroundImage case final v?) declarations.add((.backgroundImage, v));
    if (style.outline case final v?) declarations.add((.outline, v));
    if (style.aspectRatio case final v?) declarations.add((.aspectRatio, v));
    if (style.filter case final v?) declarations.add((.filter, v));
    if (style.backdropFilter case final v?) declarations.add((.backdropFilter, v));
  }

  /// 级联、入场过渡和关键帧顺序消费同一份稀疏声明。
  final declarations = <(TransitionField, Object)>[];

  /// 只有继承剪枝或动画覆盖需要位图，普通首挂只消费声明表。
  late final FieldMask declaredMask = FieldSpecs.maskOf(declarations.map((entry) => entry.$1));

  static final _specs = Expando<StyleSpec>();

  /// 相同的声明对象只编译一次；不同状态共享字段表，不共享求值输入。
  static StyleSpec of(Style style) => _specs[style] ??= StyleSpec(style);

  // 只存从默认继承输入算出的纯声明结果。跟随声明身份回收，没有最近父级或宿主槽。
  ResolvedStyle? _defaults;

  // 本地盒不继承任何父值。同一静态声明在不同父级下也只解析一次尺寸和装饰。
  ResolvedBox? _staticBox;

  /// 基础层和变体使用同一份稀疏写入逻辑。
  /// 只有基础层可整组复用；变体必须保留更低层未被覆盖的字段。
  void _apply(Style layer, ResolvedStyleBuilder builder, {bool skipBox = false}) {
    builder.mergeVars(layer.vars);
    for (final (field, value) in declarations) {
      if (skipBox && field.isBoxField) break;
      field.write(builder, value);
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
