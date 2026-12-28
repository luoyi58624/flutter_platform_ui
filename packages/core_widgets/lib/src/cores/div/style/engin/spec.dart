part of 'engin.dart';

/// 单层声明的稀疏字段表与位图，挂载和后续级联共用。
@internal
final class StyleSpec {
  /// 校验整棵声明，未激活的非法分支也必须在第一次解析时报错。
  StyleSpec(this._style) {
    StyleVariants.validateConfiguration(_style);
    assert(++BenchmarkProbe.declarationListCount > 0);
    _read(_style, (field, value) => declarations.add((field, value)));
  }

  final Style _style;

  /// 仅在需要合并或读掩码时创建，变体、继承剪枝、入场和关键帧共用。
  final declarations = <(TransitionField, Object)>[];

  /// 默认继承下的静态声明可以边读边写。需要重复覆盖才保留稀疏表。
  static void _read(Style style, void Function(TransitionField, Object) put, {bool projectBox = false}) {
    // 一次读完当前层的属性。只收非空值，'auto' 必须保留以覆盖前面层级的宽度。
    if (style.color case final v?) put(.color, v);
    if (style.fontSize case final v?) put(.fontSize, v);
    if (style.fontWeight case final v?) put(.fontWeight, v);
    if (style.fontStyle case final v?) put(.fontStyle, v);
    if (style.fontFamily case final v?) put(.fontFamily, v);
    if (style.lineHeight case final v?) put(.lineHeight, v);
    if (style.letterSpacing case final v?) put(.letterSpacing, v);
    if (style.wordSpacing case final v?) put(.wordSpacing, v);
    if (style.textAlign case final v?) put(.textAlign, v);
    if (style.textShadow case final v?) put(.textShadow, v);
    if (style.textDecorationLine case final v?) put(.textDecorationLine, v);
    if (style.textDecorationColor case final v?) put(.textDecorationColor, v);
    if (style.textDecorationStyle case final v?) put(.textDecorationStyle, v);
    if (style.textDecorationThickness case final v?) put(.textDecorationThickness, v);
    if (style.fontFamilyFallback case final v?) put(.fontFamilyFallback, v);
    if (style.fontFeatureSettings case final v?) put(.fontFeatureSettings, v);
    if (style.textBackgroundColor case final v?) put(.textBackgroundColor, v);
    if (style.softWrap case final v?) put(.softWrap, v);
    if (style.textOverflow case final v?) put(.textOverflow, v);
    if (style.maxLines case final v?) put(.maxLines, v);
    if (style.fontVariationSettings case final v?) put(.fontVariationSettings, v);
    if (style.direction case final v?) put(.direction, v);
    if (style.cursor case final v?) put(.cursor, v);
    if (style.iconSize case final v?) put(.iconSize, v);
    if (style.iconColor case final v?) put(.iconColor, v);
    if (!projectBox) {
      if (style.width case final v?) put(.width, v);
      if (style.height case final v?) put(.height, v);
    }
    if (style.widthFactor case final v?) put(.widthFactor, v);
    if (style.heightFactor case final v?) put(.heightFactor, v);
    if (style.bgColor case final v? when !projectBox) put(.bgColor, v);
    if (style.padding case final v?) put(.padding, v);
    if (style.margin case final v?) put(.margin, v);
    if (style.alignment case final v?) put(.alignment, v);
    if (style.border case final v?) put(.border, v);
    if (style.borderRadius case final v?) put(.borderRadius, v);
    if (style.clipPath case final v?) put(.clipPath, v);
    if (style.boxShadow case final v?) put(.boxShadow, v);
    if (style.minWidth case final v?) put(.minWidth, v);
    if (style.maxWidth case final v?) put(.maxWidth, v);
    if (style.minHeight case final v?) put(.minHeight, v);
    if (style.maxHeight case final v?) put(.maxHeight, v);
    if (style.opacity case final v?) put(.opacity, v);
    if (style.transform case final v?) put(.transform, v);
    if (style.transformOrigin case final v?) put(.transformOrigin, v);
    if (style.clipBehavior case final v?) put(.clipBehavior, v);
    if (style.gradient case final v?) put(.gradient, v);
    if (style.backgroundImage case final v?) put(.backgroundImage, v);
    if (style.outline case final v?) put(.outline, v);
    if (style.aspectRatio case final v?) put(.aspectRatio, v);
    if (style.filter case final v?) put(.filter, v);
    if (style.backdropFilter case final v?) put(.backdropFilter, v);
  }

  /// 仅限默认继承下的静态声明。其他字段仍由同一遍扫描处理，不能因有宽高而漏掉装饰。
  /// 只给宽高和底色时直接得到不可变盒，避免先复制、再比较整份可变盒。
  static ResolvedStyle _readDefaults(Style style) {
    ResolvedStyleBuilder? builder;
    _read(style, (field, value) => field.write(builder ??= .empty(), value), projectBox: true);
    final mixed = builder;
    if (mixed != null) {
      if (style.width case final v?) TransitionField.width.write(mixed, v);
      if (style.height case final v?) TransitionField.height.write(mixed, v);
      if (style.bgColor case final v?) TransitionField.bgColor.write(mixed, v);
      return mixed.build();
    }
    final width = BoxStyleBuffer.validSize(Dimension.parse(style.width));
    final height = BoxStyleBuffer.validSize(Dimension.parse(style.height));
    if (width == null && height == null && style.bgColor == null) return .initial;
    return .new(
      box: .new(width: width, height: height, bgColor: style.bgColor),
    );
  }

  /// 只有继承剪枝或动画覆盖需要位图。
  late final FieldMask declaredMask = FieldSpecs.maskOf(declarations.map((entry) => entry.$1));

  static final _specs = Expando<StyleSpec>();

  /// 按声明身份复用字段表和掩码，不保存求值结果。
  static StyleSpec of(Style style) => _specs[style] ??= StyleSpec(style);

  /// 基础层和变体使用同一份稀疏写入逻辑。
  void _apply(ResolvedStyleBuilder builder) {
    builder.mergeVars(_style.vars);
    for (final (field, value) in declarations) {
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
