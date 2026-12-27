import 'dart:ui' as ui show lerpDouble;

import 'package:flutter/painting.dart' as flutter show BoxShadow;
import 'package:flutter/painting.dart' hide Border, BoxShadow;
import 'package:flutter/rendering.dart' show CustomClipper;
import 'package:flutter/services.dart' show MouseCursor;

import '../../styles/style/box_shadow.dart' show BoxShadow;
import '../../styles/style/dimension.dart';
import '../../styles/style/resolved.dart';
import '../../styles/style/style.dart';
import 'bit_mask.dart';
import 'builder.dart';

/// 字段插值器。约定：每个 lerper 自行处理 null 视觉端点；isDiscrete 强制 step。
typedef FieldLerper = Object? Function(Object? from, Object? to, double t);

/// 动画用的字段插值器；声明求值不需要构造或遍历插值表。
abstract final class FieldLerp {
  // ============================================================================
  // lerp helpers
  // ============================================================================

  // 不同字段共享插值器，统一 identity 早退、类型转换和原插值器的 null 规则。
  @pragma('vm:prefer-inline')
  static Object? _typed<T>(T? Function(T?, T?, double) lerp, Object? from, Object? to, double t) =>
      identical(from, to) ? from : lerp(from as T?, to as T?, t);

  static Object? _numeric(Object? from, Object? to, double t, double? fallback) {
    if (from == null && to == null) return null;
    if (from is! num? || to is! num? || (fallback == null && (from == null || to == null))) {
      return step(from, to, t);
    }
    return ui.lerpDouble(from?.toDouble() ?? fallback!, to?.toDouble() ?? fallback!, t);
  }

  /// 离散字段（含单侧 null）的兜底插值：以 t=0.5 为阈值 step。
  static Object? step(Object? from, Object? to, double t) {
    if (identical(from, to)) return from;
    return t < 0.5 ? from : to;
  }

  /// 颜色字段插值（color / textDecorationColor / textBackgroundColor / bgColor）。
  static Object? color(Object? from, Object? to, double t) => _typed(PremulColor.lerp, from, to, t);

  /// 通用 double 插值（fontSize / lineHeight / textDecorationThickness / aspectRatio）。
  static Object? doubleValue(Object? from, Object? to, double t) => _numeric(from, to, t, null);

  /// double 字段插值（initial value 为 0 的字段）：letterSpacing / wordSpacing /
  /// outlineOffset。
  static Object? doubleZero(Object? from, Object? to, double t) => _numeric(from, to, t, 0);

  /// 不透明度默认 1；自然尺寸轴的 factor 缺省也表示 1 倍。
  /// 两者单侧为 null 时都从 1 平滑过渡，结束时仍恢复真实目标。
  static Object? doubleOne(Object? from, Object? to, double t) => _numeric(from, to, t, 1);

  /// EdgeInsetsGeometry 字段插值（padding / margin）。
  static Object? edgeInsets(Object? from, Object? to, double t) => _typed(EdgeInsetsGeometry.lerp, from, to, t);

  /// Border 字段插值。
  static Object? border(Object? from, Object? to, double t) => _typed(Border.lerp, from, to, t);

  /// Outline 聚合字段插值。
  static Object? outline(Object? from, Object? to, double t) => _typed(Outline.lerp, from, to, t);

  /// Filter 聚合字段插值。
  ///
  /// **空值语义**：null 视觉等价 [Filter.identity]（blur=0、saturate=1 等
  /// CSS 恒等默认值），单侧 null 替换为 identity 后各分量平滑渐入 / 渐出。
  /// 完成态由 driver 写回原 to（含 null），避免 committed style 残留 identity。
  static Object? filter(Object? from, Object? to, double t) => _typed(Filter.lerp, from, to, t);

  /// BoxShadow 列表插值。
  static Object? boxShadows(Object? from, Object? to, double t) => _typed(BoxShadow.lerpList, from, to, t);

  /// 文本阴影按预乘 alpha 插值，列表长度差按原生 scale 规则渐入渐出。
  ///
  /// color 分量覆盖为 [PremulColor.lerp]（预乘 alpha，同 [BoxShadow.lerp] 口径）；
  /// 几何分量（offset / blur）与列表长度差的 scale 渐入渐出沿用 Flutter 语义。
  static Object? shadows(Object? from, Object? to, double t) {
    if (identical(from, to)) return from;
    final a = (from as List<Shadow>?) ?? const <Shadow>[];
    final b = (to as List<Shadow>?) ?? const <Shadow>[];
    final common = a.length < b.length ? a.length : b.length;
    return <Shadow>[
      for (var i = 0; i < common; i++)
        Shadow(
          color: PremulColor.lerp(a[i].color, b[i].color, t)!,
          offset: Offset.lerp(a[i].offset, b[i].offset, t)!,
          blurRadius: ui.lerpDouble(a[i].blurRadius, b[i].blurRadius, t)!,
        ),
      for (var i = common; i < a.length; i++) a[i].scale(1 - t),
      for (var i = common; i < b.length; i++) b[i].scale(t),
    ];
  }

  /// FontWeight 插值。
  static Object? fontWeight(Object? from, Object? to, double t) => _typed(FontWeight.lerp, from, to, t);

  /// 渐变插值，缺失端点时使用离散切换。
  static Object? gradient(Object? from, Object? to, double t) => _typed(Gradient.lerp, from, to, t);

  /// AlignmentGeometry 字段插值（alignment / transformOrigin）。
  static Object? alignment(Object? from, Object? to, double t) {
    if (identical(from, to)) return from;
    if (from == null || to == null) return step(from, to, t);
    return AlignmentGeometry.lerp(from as AlignmentGeometry, to as AlignmentGeometry, t);
  }

  /// Transform 字段插值。
  ///
  /// transform 的 null 视觉等价 identity；单侧 null 时按 identity scale 参与插值，
  /// 让 `null -> scale/translate` 和 `transform -> null` 都连续过渡。动画完成态
  /// 仍由 driver 写回原始 target（可能为 null），避免 committed style 永久保留
  /// identity transform。
  static Object? transform(Object? from, Object? to, double t) => _typed(Transform.lerp, from, to, t);

  /// BorderRadiusGeometry 字段插值。
  static Object? borderRadius(Object? from, Object? to, double t) => _typed(BorderRadiusGeometry.lerp, from, to, t);

  /// 长度字段插值（width / height / minWidth / maxWidth / minHeight / maxHeight）。
  static Object? length(Object? from, Object? to, double t) {
    if (from == null || to == null) return step(from, to, t);
    final a = from is Dimension ? from : Dimension.parse(from);
    final b = to is Dimension ? to : Dimension.parse(to);
    if (a == null || b == null) return step(from, to, t);
    return Dimension.lerp(a, b, t);
  }
}

/// 字段本身就是规则的入口。读写、插值使用穷尽匹配，继承与刷新属性随枚举值声明。
/// 直接访问声明和结果，不在首挂创建三组映射、索引表和每个字段的读写闭包。
extension FieldSpecs on TransitionField {
  /// 局部盒是字段表的最后一组，重用静态盒时可在这一组开头停止写入。
  bool get isBoxField => index >= TransitionField.width.index;

  /// 读取原始声明，null 不参与覆盖，'auto' 仍然是一项声明。
  Object? declaration(Style s) => switch (this) {
    .color => s.color,
    .fontSize => s.fontSize,
    .fontWeight => s.fontWeight,
    .fontStyle => s.fontStyle,
    .fontFamily => s.fontFamily,
    .lineHeight => s.lineHeight,
    .letterSpacing => s.letterSpacing,
    .wordSpacing => s.wordSpacing,
    .textAlign => s.textAlign,
    .textShadow => s.textShadow,
    .textDecorationLine => s.textDecorationLine,
    .textDecorationColor => s.textDecorationColor,
    .textDecorationStyle => s.textDecorationStyle,
    .textDecorationThickness => s.textDecorationThickness,
    .fontFamilyFallback => s.fontFamilyFallback,
    .fontFeatureSettings => s.fontFeatureSettings,
    .textBackgroundColor => s.textBackgroundColor,
    .softWrap => s.softWrap,
    .textOverflow => s.textOverflow,
    .maxLines => s.maxLines,
    .fontVariationSettings => s.fontVariationSettings,
    .direction => s.direction,
    .cursor => s.cursor,
    .pointerEvents => s.pointerEvents,
    .iconSize => s.iconSize,
    .iconColor => s.iconColor,
    .width => s.width,
    .height => s.height,
    .widthFactor => s.widthFactor,
    .heightFactor => s.heightFactor,
    .bgColor => s.bgColor,
    .padding => s.padding,
    .margin => s.margin,
    .alignment => s.alignment,
    .border => s.border,
    .borderRadius => s.borderRadius,
    .clipPath => s.clipPath,
    .boxShadow => s.boxShadow,
    .minWidth => s.minWidth,
    .maxWidth => s.maxWidth,
    .minHeight => s.minHeight,
    .maxHeight => s.maxHeight,
    .opacity => s.opacity,
    .transform => s.transform,
    .transformOrigin => s.transformOrigin,
    .clipBehavior => s.clipBehavior,
    .gradient => s.gradient,
    .backgroundImage => s.backgroundImage,
    .outline => s.outline,
    .aspectRatio => s.aspectRatio,
    .filter => s.filter,
    .backdropFilter => s.backdropFilter,
  };

  /// 比较当前帧、动画取端点和继承传播都读取同一处结果。
  Object? read(ResolvedStyle s) => switch (this) {
    .color => s.textStyle.color,
    .fontSize => s.textStyle.fontSize,
    .fontWeight => s.textStyle.fontWeight,
    .fontStyle => s.textStyle.fontStyle,
    .fontFamily => s.textStyle.fontFamily,
    .lineHeight => s.textStyle.height,
    .letterSpacing => s.textStyle.letterSpacing,
    .wordSpacing => s.textStyle.wordSpacing,
    .textAlign => s.textAlign,
    .textShadow => s.textStyle.shadows,
    .textDecorationLine => s.textDecorationLine,
    .textDecorationColor => s.textStyle.decorationColor,
    .textDecorationStyle => s.textStyle.decorationStyle,
    .textDecorationThickness => s.textStyle.decorationThickness,
    .fontFamilyFallback => s.textStyle.fontFamilyFallback,
    .fontFeatureSettings => s.textStyle.fontFeatures,
    .textBackgroundColor => s.textBackgroundColor,
    .softWrap => s.softWrap,
    .textOverflow => s.textOverflow,
    .maxLines => s.maxLines,
    .fontVariationSettings => s.textStyle.fontVariations,
    .direction => s.inheritedBox.direction,
    .cursor => s.inheritedBox.cursor,
    .pointerEvents => s.inheritedBox.pointerEvents,
    .iconSize => s.inheritedBox.iconSize,
    .iconColor => s.inheritedBox.iconColor,
    .width => s.box.width,
    .height => s.box.height,
    .widthFactor => s.box.widthFactor,
    .heightFactor => s.box.heightFactor,
    .bgColor => s.box.bgColor,
    .padding => s.box.padding,
    .margin => s.box.margin,
    .alignment => s.box.alignment,
    .border => s.box.border,
    .borderRadius => s.box.borderRadius,
    .clipPath => s.box.clipPath,
    .boxShadow => s.box.boxShadow,
    .minWidth => s.box.minWidth,
    .maxWidth => s.box.maxWidth,
    .minHeight => s.box.minHeight,
    .maxHeight => s.box.maxHeight,
    .opacity => s.box.opacity,
    .transform => s.box.transform,
    .transformOrigin => s.box.transformOrigin,
    .clipBehavior => s.box.clipBehavior,
    .gradient => s.box.gradient,
    .backgroundImage => s.box.backgroundImage,
    .outline => s.box.outline,
    .aspectRatio => s.box.aspectRatio,
    .filter => s.box.filter,
    .backdropFilter => s.box.backdropFilter,
  };

  /// 写当前层声明或动画采样，长度在这里规范化；未写入的分组不分配缓冲区。
  void write(ResolvedStyleBuilder b, Object? v) => switch (this) {
    .color => b.text.color = v as Color?,
    .fontSize => b.text.fontSize = _parseDouble(v),
    .fontWeight => b.text.fontWeight = v as FontWeight?,
    .fontStyle => b.text.fontStyle = v as FontStyle?,
    .fontFamily => b.text.fontFamily = v as String?,
    .lineHeight => b.text.height = _parseDouble(v),
    .letterSpacing => b.text.letterSpacing = _parseDouble(v),
    .wordSpacing => b.text.wordSpacing = _parseDouble(v),
    .textAlign => b.textAlign = v as TextAlign?,
    .textShadow => b.text.shadows = v as List<Shadow>?,
    .textDecorationLine => b.textDecorationLine = v as TextDecoration?,
    .textDecorationColor => b.text.decorationColor = v as Color?,
    .textDecorationStyle => b.text.decorationStyle = v as TextDecorationStyle?,
    .textDecorationThickness => b.text.decorationThickness = _parseDouble(v),
    .fontFamilyFallback => b.text.fontFamilyFallback = v as List<String>?,
    .fontFeatureSettings => b.text.fontFeatures = v as List<FontFeature>?,
    .textBackgroundColor => b.textBackgroundColor = v as Color?,
    .softWrap => b.softWrap = v as bool?,
    .textOverflow => b.textOverflow = v as TextOverflow?,
    .maxLines => b.maxLines = _parseInt(v),
    .fontVariationSettings => b.text.fontVariations = v as List<FontVariation>?,
    .direction => b.inheritedBox.direction = v as TextDirection?,
    .cursor => b.inheritedBox.cursor = v as MouseCursor?,
    .pointerEvents => b.inheritedBox.pointerEvents = v as PointerEvents?,
    .iconSize => b.inheritedBox.iconSize = _parseDouble(v),
    .iconColor => b.inheritedBox.iconColor = v as Color?,
    .width => b.box.width = Dimension.parse(v),
    .height => b.box.height = Dimension.parse(v),
    .widthFactor => b.box.widthFactor = _parseDouble(v),
    .heightFactor => b.box.heightFactor = _parseDouble(v),
    .bgColor => b.box.bgColor = v as Color?,
    .padding => b.box.padding = v as EdgeInsetsGeometry?,
    .margin => b.box.margin = v as EdgeInsetsGeometry?,
    .alignment => b.box.alignment = v as AlignmentGeometry?,
    .border => b.box.border = v as Border?,
    .borderRadius => b.box.borderRadius = v as BorderRadiusGeometry?,
    .clipPath => b.box.clipPath = v as CustomClipper<Path>?,
    .boxShadow => b.box.boxShadow = v as List<flutter.BoxShadow>?,
    .minWidth => b.box.minWidth = Dimension.parse(v),
    .maxWidth => b.box.maxWidth = Dimension.parse(v),
    .minHeight => b.box.minHeight = Dimension.parse(v),
    .maxHeight => b.box.maxHeight = Dimension.parse(v),
    .opacity => b.box.opacity = _parseDouble(v),
    .transform => b.box.transform = v as Transform?,
    .transformOrigin => b.box.transformOrigin = v as AlignmentGeometry?,
    .clipBehavior => b.box.clipBehavior = v as Clip?,
    .gradient => b.box.gradient = v as Gradient?,
    .backgroundImage => b.box.backgroundImage = v as DecorationImage?,
    .outline => b.box.outline = v as Outline?,
    .aspectRatio => b.box.aspectRatio = _parseDouble(v),
    .filter => b.box.filter = v as Filter?,
    .backdropFilter => b.box.backdropFilter = v as Filter?,
  };

  static double? _parseDouble(Object? v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    assert(false, "double 字段只接受 num / null；拒绝 ${v.runtimeType}: $v");
    return null;
  }

  static int? _parseInt(Object? v) {
    if (v == null) return null;
    if (v is int) return v;
    assert(false, "int 字段只接受 int / null；拒绝 ${v.runtimeType}: $v");
    return null;
  }

  /// 只有动画路径需要取得插值函数。离散性直接由 step 决定。
  FieldLerper get lerp => switch (this) {
    .color || .textDecorationColor || .textBackgroundColor || .iconColor || .bgColor => FieldLerp.color,
    .fontSize || .lineHeight || .textDecorationThickness || .iconSize || .aspectRatio => FieldLerp.doubleValue,
    .fontWeight => FieldLerp.fontWeight,
    .fontStyle ||
    .fontFamily ||
    .textAlign ||
    .textDecorationLine ||
    .textDecorationStyle ||
    .fontFamilyFallback ||
    .fontFeatureSettings ||
    .softWrap ||
    .textOverflow ||
    .maxLines ||
    .fontVariationSettings ||
    .direction ||
    .cursor ||
    .pointerEvents ||
    .clipPath ||
    .clipBehavior ||
    .backgroundImage => FieldLerp.step,
    .letterSpacing || .wordSpacing => FieldLerp.doubleZero,
    .textShadow => FieldLerp.shadows,
    .width || .height || .minWidth || .maxWidth || .minHeight || .maxHeight => FieldLerp.length,
    .widthFactor || .heightFactor || .opacity => FieldLerp.doubleOne,
    .padding || .margin => FieldLerp.edgeInsets,
    .alignment || .transformOrigin => FieldLerp.alignment,
    .border => FieldLerp.border,
    .borderRadius => FieldLerp.borderRadius,
    .boxShadow => FieldLerp.boxShadows,
    .transform => FieldLerp.transform,
    .gradient => FieldLerp.gradient,
    .outline => FieldLerp.outline,
    .filter || .backdropFilter => FieldLerp.filter,
  };

  /// 离散字段不启动插值动画。
  bool get isDiscrete => lerp == FieldLerp.step;

  static FieldMask _maskWhere(bool Function(TransitionField) predicate) =>
      maskOf(TransitionField.values.where(predicate));

  /// 无效的自然尺寸倍数视为未声明。
  static double? validFactor(double? value) {
    final valid = value == null || value.isFinite && value >= 0;
    assert(valid, '尺寸因子必须是非负有限数。');
    return valid ? value : null;
  }

  /// 字段集合折叠为跨平台安全位图。
  static FieldMask maskOf(Iterable<TransitionField> fields) =>
      fields.fold(FieldMask.empty, (mask, field) => FieldMask.setBit(mask, field.index));
}

/// 与 [TransitionField] 的三组枚举同序，按组首字段划界，不依赖位图的分段位置。
final FieldMask textGroupMask = FieldSpecs._maskWhere((f) => f.index < TransitionField.direction.index);
final FieldMask inheritedBoxGroupMask = FieldSpecs._maskWhere(
  (f) => f.index >= TransitionField.direction.index && f.index < TransitionField.width.index,
);
final FieldMask boxGroupMask = FieldSpecs._maskWhere((f) => f.isBoxField);

/// 所有继承字段（`TransitionField.isInherited = true`）的位图。
final FieldMask inheritedFieldsMask = FieldSpecs._maskWhere((s) => s.isInherited);

/// 所有影响布局的字段位图。
final FieldMask layoutAffectingMask = FieldSpecs._maskWhere((s) => s.affectsLayout);

/// 所有影响绘制的字段位图。
final FieldMask paintAffectingMask = FieldSpecs._maskWhere((s) => s.affectsPaint);

/// 影响溢出命中边界（OverflowHitBounds）的 **paint-only** 字段位图。
///
/// transform / transformOrigin 变化不触发 relayout（paintOnlyDamage），但
/// 会改变节点暴露给父级的命中边界映射；clipBehavior / clipPath 决定子树溢出
/// 是否外传，切换后缓存的聚合边界同样失效——[DamageRouter.route] 命中此 mask 时
/// 额外走 `markHitBoundsDirty`（layout 字段无需入位：performLayout 入口已标脏）。
final FieldMask hitBoundsAffectingPaintOnlyMask = FieldMask.or(
  FieldMask.or(FieldMask.bit(TransitionField.transform.index), FieldMask.bit(TransitionField.transformOrigin.index)),
  FieldMask.or(FieldMask.bit(TransitionField.clipBehavior.index), FieldMask.bit(TransitionField.clipPath.index)),
);

/// 影响「文本排版」的字段位图（文字 / inheritedBox 两组内 damage
/// 含 layout 位的字段）。
final FieldMask textLayoutAffectingMask = FieldMask.and(
  FieldMask.or(textGroupMask, inheritedBoxGroupMask),
  layoutAffectingMask,
);

/// 按字段顺序读取位图，避免内部传播往返构造 Set。
extension StyleFieldMask on FieldMask {
  /// 枚举已设置的字段。
  Iterable<TransitionField> get fields sync* {
    var remaining = this;
    while (remaining.isNotEmpty) {
      final index = FieldMask.lowestIndex(remaining);
      yield TransitionField.values[index];
      remaining = FieldMask.clearBit(remaining, index);
    }
  }
}
