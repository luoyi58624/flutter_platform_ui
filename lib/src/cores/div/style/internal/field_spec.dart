import 'dart:ui' as ui show lerpDouble;

import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show CustomClipper;
import 'package:flutter/services.dart' show MouseCursor;

import 'bit_mask.dart';
import '../dimension.dart';
import '../resolved/builder.dart';
import '../resolved/style.dart';

import '../../style.dart';

/// 从已提交样式读取字段。
typedef FieldReader = Object? Function(ElResolvedStyle style);

/// 写字段到 builder（cascade 内部用）。
typedef FieldWriter = void Function(ResolvedStyleBuilder builder, Object? value);

/// 字段插值器。约定：每个 lerper 自行处理 null 视觉端点；isDiscrete 强制 step。
typedef FieldLerper = Object? Function(Object? from, Object? to, double t);

/// 单个可动画字段的完整元数据。
///
/// 集中字段行为；字段 ID 与分组由其所在元数据表确定。
/// cascade / 动画 / damage 路由都查同一张表，避免多处 switch。
typedef FieldSpec = ({
  /// 从声明样式读取原值，和解析后的读取共用字段表。
  Object? Function(ElStyle) declaration,

  /// 读当前值。
  FieldReader read,

  /// 写到 builder。
  FieldWriter write,

  /// 插值函数。
  FieldLerper lerp,

  /// 变化是否需要重新布局，和继承属性独立。
  bool affectsLayout,

  /// 变化是否需要重新绘制，和布局属性独立。
  bool affectsPaint,

  /// CSS 是否继承。注意 inheritedText group 内不是所有字段都继承。
  bool isInherited,

  /// 是否离散字段（枚举/bool/字符串等不能 lerp）。
  bool isDiscrete,
});

/// 字段插值器；字段表按函数引用登记，cascade 与动画共用。
abstract final class FieldLerp {
  // ============================================================================
  // lerp helpers
  // ============================================================================

  // 静态方法供字段表按引用登记；统一 identity 早退、类型转换和原插值器的 null 规则。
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
  static Object? color(Object? from, Object? to, double t) => _typed(ElPremulColor.lerp, from, to, t);

  /// 通用 double 插值（fontSize / lineHeight / textDecorationThickness / aspectRatio）。
  static Object? doubleValue(Object? from, Object? to, double t) => _numeric(from, to, t, null);

  /// double 字段插值（initial value 为 0 的字段）：letterSpacing / wordSpacing /
  /// outlineOffset。
  static Object? doubleZero(Object? from, Object? to, double t) => _numeric(from, to, t, 0);

  /// opacity 字段插值。
  static Object? opacity(Object? from, Object? to, double t) => _numeric(from, to, t, 1);

  /// 尺寸 factor 字段插值。
  ///
  /// ElView 的 auto 轴默认 hug 自然盒，几何上等价 factor=1；因此
  /// widthFactor / heightFactor 的单侧 null 用 1.0 替换后线性插值，变体进入
  /// 与退出都不会在 null 端瞬跳。
  static Object? factor(Object? from, Object? to, double t) => opacity(from, to, t);

  /// EdgeInsetsGeometry 字段插值（padding / margin）。
  static Object? edgeInsets(Object? from, Object? to, double t) => _typed(EdgeInsetsGeometry.lerp, from, to, t);

  /// ElBorder 字段插值。
  static Object? border(Object? from, Object? to, double t) => _typed(ElBorder.lerp, from, to, t);

  /// ElOutline 聚合字段插值。
  static Object? outline(Object? from, Object? to, double t) => _typed(ElOutline.lerp, from, to, t);

  /// ElFilter 聚合字段插值。
  ///
  /// **空值语义**：null 视觉等价 [ElFilter.identity]（blur=0、saturate=1 等
  /// CSS 恒等默认值），单侧 null 替换为 identity 后各分量平滑渐入 / 渐出。
  /// 完成态由 driver 写回原 to（含 null），避免 committed style 残留 identity。
  static Object? filter(Object? from, Object? to, double t) => _typed(ElFilter.lerp, from, to, t);

  /// BoxShadow 列表插值。
  static Object? boxShadows(Object? from, Object? to, double t) => _typed(ElBoxShadow.lerpList, from, to, t);

  /// 文本阴影按预乘 alpha 插值，列表长度差按原生 scale 规则渐入渐出。
  ///
  /// color 分量覆盖为 [ElPremulColor.lerp]（预乘 alpha，同 [ElBoxShadow.lerp] 口径）；
  /// 几何分量（offset / blur）与列表长度差的 scale 渐入渐出沿用 Flutter 语义。
  static Object? shadows(Object? from, Object? to, double t) {
    if (identical(from, to)) return from;
    final a = (from as List<Shadow>?) ?? const <Shadow>[];
    final b = (to as List<Shadow>?) ?? const <Shadow>[];
    final common = a.length < b.length ? a.length : b.length;
    return <Shadow>[
      for (var i = 0; i < common; i++)
        Shadow(
          color: ElPremulColor.lerp(a[i].color, b[i].color, t)!,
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

  /// ElTransform 字段插值。
  ///
  /// transform 的 null 视觉等价 identity；单侧 null 时按 identity scale 参与插值，
  /// 让 `null -> scale/translate` 和 `transform -> null` 都连续过渡。动画完成态
  /// 仍由 driver 写回原始 target（可能为 null），避免 committed style 永久保留
  /// identity transform。
  static Object? transform(Object? from, Object? to, double t) => _typed(ElTransform.lerp, from, to, t);

  /// BorderRadiusGeometry 字段插值。
  static Object? borderRadius(Object? from, Object? to, double t) => _typed(BorderRadiusGeometry.lerp, from, to, t);

  /// 长度字段插值（width / height / minWidth / maxWidth / minHeight / maxHeight）。
  static Object? length(Object? from, Object? to, double t) {
    if (from == null || to == null) return step(from, to, t);
    final a = from is ElDimension ? from : ElDimension.parse(from);
    final b = to is ElDimension ? to : ElDimension.parse(to);
    if (a == null || b == null) return step(from, to, t);
    return ElDimension.lerp(a, b, t);
  }
}

/// 字段元数据表与查询；cascade、动画和 damage 路由都从这里取字段规则。
abstract final class FieldSpecs {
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

  // 字段表只在库初始化时构建，级联与动画复用同一组读写函数。
  static FieldSpec _field(
    Object? Function(ElStyle) declaration,
    FieldReader read,
    FieldWriter write,
    FieldLerper lerp, {
    bool layout = false,
    bool paint = false,
    bool inherited = false,
    bool discrete = false,
  }) => (
    declaration: declaration,
    read: read,
    write: write,
    lerp: lerp,
    affectsLayout: layout,
    affectsPaint: paint,
    isInherited: inherited,
    isDiscrete: discrete,
  );

  static final _inheritedTextSpecs = <ElTransitionField, FieldSpec>{
    ElTransitionField.color: _field(
      (s) => s.color,
      (s) => s.inheritedText.color,
      (b, v) => b.writeColor(v as Color?),
      FieldLerp.color,
      paint: true,
      inherited: true,
    ),
    ElTransitionField.fontSize: _field(
      (s) => s.fontSize,
      (s) => s.inheritedText.fontSize,
      (b, v) => b.writeFontSize(_parseDouble(v)),
      FieldLerp.doubleValue,
      layout: true,
      inherited: true,
    ),
    ElTransitionField.fontWeight: _field(
      (s) => s.fontWeight,
      (s) => s.inheritedText.fontWeight,
      (b, v) => b.writeFontWeight(v as FontWeight?),
      FieldLerp.fontWeight,
      layout: true,
      inherited: true,
    ),
    ElTransitionField.fontStyle: _field(
      (s) => s.fontStyle,
      (s) => s.inheritedText.fontStyle,
      (b, v) => b.writeFontStyle(v as FontStyle?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.fontFamily: _field(
      (s) => s.fontFamily,
      (s) => s.inheritedText.fontFamily,
      (b, v) => b.writeFontFamily(v as String?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.fontFamilyFallback: _field(
      (s) => s.fontFamilyFallback,
      (s) => s.inheritedText.fontFamilyFallback,
      (b, v) => b.writeFontFamilyFallback(v as List<String>?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.lineHeight: _field(
      (s) => s.lineHeight,
      (s) => s.inheritedText.lineHeight,
      (b, v) => b.writeLineHeight(_parseDouble(v)),
      FieldLerp.doubleValue,
      layout: true,
      inherited: true,
    ),
    ElTransitionField.letterSpacing: _field(
      (s) => s.letterSpacing,
      (s) => s.inheritedText.letterSpacing,
      (b, v) => b.writeLetterSpacing(_parseDouble(v)),
      FieldLerp.doubleZero,
      layout: true,
      inherited: true,
    ),
    ElTransitionField.wordSpacing: _field(
      (s) => s.wordSpacing,
      (s) => s.inheritedText.wordSpacing,
      (b, v) => b.writeWordSpacing(_parseDouble(v)),
      FieldLerp.doubleZero,
      layout: true,
      inherited: true,
    ),
    ElTransitionField.fontFeatureSettings: _field(
      (s) => s.fontFeatureSettings,
      (s) => s.inheritedText.fontFeatureSettings,
      (b, v) => b.writeFontFeatureSettings(v as List<FontFeature>?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.fontVariationSettings: _field(
      (s) => s.fontVariationSettings,
      (s) => s.inheritedText.fontVariationSettings,
      (b, v) => b.writeFontVariationSettings(v as List<FontVariation>?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.textAlign: _field(
      (s) => s.textAlign,
      (s) => s.inheritedText.textAlign,
      (b, v) => b.writeTextAlign(v as TextAlign?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.textShadow: _field(
      (s) => s.textShadow,
      (s) => s.inheritedText.textShadow,
      (b, v) => b.writeTextShadow(v as List<Shadow>?),
      FieldLerp.shadows,
      paint: true,
      inherited: true,
    ),
    ElTransitionField.textGradient: _field(
      (s) => s.textGradient,
      (s) => s.inheritedText.textGradient,
      (b, v) => b.writeTextGradient(v as Gradient?),
      FieldLerp.gradient,
      paint: true,
      inherited: true,
    ),
    ElTransitionField.textDecorationLine: _field(
      (s) => s.textDecorationLine,
      (s) => s.inheritedText.textDecorationLine,
      (b, v) => b.writeTextDecorationLine(v as TextDecoration?),
      FieldLerp.step,
      paint: true,
      discrete: true,
    ),
    ElTransitionField.textDecorationColor: _field(
      (s) => s.textDecorationColor,
      (s) => s.inheritedText.textDecorationColor,
      (b, v) => b.writeTextDecorationColor(v as Color?),
      FieldLerp.color,
      paint: true,
      inherited: true,
    ),
    ElTransitionField.textDecorationStyle: _field(
      (s) => s.textDecorationStyle,
      (s) => s.inheritedText.textDecorationStyle,
      (b, v) => b.writeTextDecorationStyle(v as TextDecorationStyle?),
      FieldLerp.step,
      paint: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.textDecorationThickness: _field(
      (s) => s.textDecorationThickness,
      (s) => s.inheritedText.textDecorationThickness,
      (b, v) => b.writeTextDecorationThickness(_parseDouble(v)),
      FieldLerp.doubleValue,
      paint: true,
      inherited: true,
    ),
    ElTransitionField.textBackgroundColor: _field(
      (s) => s.textBackgroundColor,
      (s) => s.inheritedText.textBackgroundColor,
      (b, v) => b.writeTextBackgroundColor(v as Color?),
      FieldLerp.color,
      paint: true,
    ),
    ElTransitionField.softWrap: _field(
      (s) => s.softWrap,
      (s) => s.inheritedText.softWrap,
      (b, v) => b.writeSoftWrap(v as bool?),
      FieldLerp.step,
      layout: true,
      discrete: true,
    ),
    ElTransitionField.textOverflow: _field(
      (s) => s.textOverflow,
      (s) => s.inheritedText.textOverflow,
      (b, v) => b.writeTextOverflow(v as TextOverflow?),
      FieldLerp.step,
      layout: true,
      paint: true,
      discrete: true,
    ),
    ElTransitionField.maxLines: _field(
      (s) => s.maxLines,
      (s) => s.inheritedText.maxLines,
      (b, v) => b.writeMaxLines(_parseInt(v)),
      FieldLerp.step,
      layout: true,
      discrete: true,
    ),
  };

  static final _inheritedBoxSpecs = <ElTransitionField, FieldSpec>{
    ElTransitionField.direction: _field(
      (s) => s.direction,
      (s) => s.inheritedBox.direction,
      (b, v) => b.writeDirection(v as TextDirection?),
      FieldLerp.step,
      layout: true,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.cursor: _field(
      (s) => s.cursor,
      (s) => s.inheritedBox.cursor,
      (b, v) => b.writeCursor(v as MouseCursor?),
      FieldLerp.step,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.pointerEvents: _field(
      (s) => s.pointerEvents,
      (s) => s.inheritedBox.pointerEvents,
      (b, v) => b.writePointerEvents(v as ElPointerEvents?),
      FieldLerp.step,
      inherited: true,
      discrete: true,
    ),
    ElTransitionField.iconSize: _field(
      (s) => s.iconSize,
      (s) => s.inheritedBox.iconSize,
      (b, v) => b.writeIconSize(_parseDouble(v)),
      FieldLerp.doubleValue,
      layout: true,
      inherited: true,
    ),
    ElTransitionField.iconColor: _field(
      (s) => s.iconColor,
      (s) => s.inheritedBox.iconColor,
      (b, v) => b.writeIconColor(v as Color?),
      FieldLerp.color,
      paint: true,
      inherited: true,
    ),
  };

  static final _boxSpecs = <ElTransitionField, FieldSpec>{
    ElTransitionField.width: _field(
      (s) => s.width,
      (s) => s.box.width,
      (b, v) => b.writeWidth(ElDimension.parse(v)),
      FieldLerp.length,
      layout: true,
    ),
    ElTransitionField.height: _field(
      (s) => s.height,
      (s) => s.box.height,
      (b, v) => b.writeHeight(ElDimension.parse(v)),
      FieldLerp.length,
      layout: true,
    ),
    ElTransitionField.widthFactor: _field(
      (s) => s.widthFactor,
      (s) => s.box.widthFactor,
      (b, v) => b.writeWidthFactor(_parseDouble(v)),
      FieldLerp.factor,
      layout: true,
    ),
    ElTransitionField.heightFactor: _field(
      (s) => s.heightFactor,
      (s) => s.box.heightFactor,
      (b, v) => b.writeHeightFactor(_parseDouble(v)),
      FieldLerp.factor,
      layout: true,
    ),
    ElTransitionField.bgColor: _field(
      (s) => s.bgColor,
      (s) => s.box.bgColor,
      (b, v) => b.writeBgColor(v as Color?),
      FieldLerp.color,
      paint: true,
    ),
    ElTransitionField.padding: _field(
      (s) => s.padding,
      (s) => s.box.padding,
      (b, v) => b.writePadding(v as EdgeInsetsGeometry?),
      FieldLerp.edgeInsets,
      layout: true,
    ),
    ElTransitionField.margin: _field(
      (s) => s.margin,
      (s) => s.box.margin,
      (b, v) => b.writeMargin(v as EdgeInsetsGeometry?),
      FieldLerp.edgeInsets,
      layout: true,
    ),
    ElTransitionField.alignment: _field(
      (s) => s.alignment,
      (s) => s.box.alignment,
      (b, v) => b.writeAlignment(v as AlignmentGeometry?),
      FieldLerp.alignment,
      layout: true,
    ),
    ElTransitionField.border: _field(
      (s) => s.border,
      (s) => s.box.border,
      (b, v) => b.writeBorder(v as ElBorder?),
      FieldLerp.border,
      paint: true,
    ),
    ElTransitionField.borderRadius: _field(
      (s) => s.borderRadius,
      (s) => s.box.borderRadius,
      (b, v) => b.writeBorderRadius(v as BorderRadiusGeometry?),
      FieldLerp.borderRadius,
      paint: true,
    ),
    ElTransitionField.clipPath: _field(
      (s) => s.clipPath,
      (s) => s.box.clipPath,
      (b, v) => b.writeClipPath(v as CustomClipper<Path>?),
      FieldLerp.step,
      paint: true,
      discrete: true,
    ),
    ElTransitionField.boxShadow: _field(
      (s) => s.boxShadow,
      (s) => s.box.boxShadow,
      (b, v) => b.writeBoxShadow(v as List<BoxShadow>?),
      FieldLerp.boxShadows,
      paint: true,
    ),
    ElTransitionField.minWidth: _field(
      (s) => s.minWidth,
      (s) => s.box.minWidth,
      (b, v) => b.writeMinWidth(ElDimension.parse(v)),
      FieldLerp.length,
      layout: true,
    ),
    ElTransitionField.maxWidth: _field(
      (s) => s.maxWidth,
      (s) => s.box.maxWidth,
      (b, v) => b.writeMaxWidth(ElDimension.parse(v)),
      FieldLerp.length,
      layout: true,
    ),
    ElTransitionField.minHeight: _field(
      (s) => s.minHeight,
      (s) => s.box.minHeight,
      (b, v) => b.writeMinHeight(ElDimension.parse(v)),
      FieldLerp.length,
      layout: true,
    ),
    ElTransitionField.maxHeight: _field(
      (s) => s.maxHeight,
      (s) => s.box.maxHeight,
      (b, v) => b.writeMaxHeight(ElDimension.parse(v)),
      FieldLerp.length,
      layout: true,
    ),
    ElTransitionField.opacity: _field(
      (s) => s.opacity,
      (s) => s.box.opacity,
      (b, v) => b.writeOpacity(_parseDouble(v)),
      FieldLerp.opacity,
      paint: true,
    ),
    ElTransitionField.transform: _field(
      (s) => s.transform,
      (s) => s.box.transform,
      (b, v) => b.writeTransform(v as ElTransform?),
      FieldLerp.transform,
      paint: true,
    ),
    ElTransitionField.transformOrigin: _field(
      (s) => s.transformOrigin,
      (s) => s.box.transformOrigin,
      (b, v) => b.writeTransformOrigin(v as AlignmentGeometry?),
      FieldLerp.alignment,
      paint: true,
    ),
    ElTransitionField.clipBehavior: _field(
      (s) => s.clipBehavior,
      (s) => s.box.clipBehavior,
      (b, v) => b.writeClipBehavior(v as Clip?),
      FieldLerp.step,
      paint: true,
      discrete: true,
    ),
    ElTransitionField.gradient: _field(
      (s) => s.gradient,
      (s) => s.box.gradient,
      (b, v) => b.writeGradient(v as Gradient?),
      FieldLerp.gradient,
      paint: true,
    ),
    ElTransitionField.backgroundImage: _field(
      (s) => s.backgroundImage,
      (s) => s.box.backgroundImage,
      (b, v) => b.writeBackgroundImage(v as DecorationImage?),
      FieldLerp.step,
      paint: true,
      discrete: true,
    ),
    ElTransitionField.outline: _field(
      (s) => s.outline,
      (s) => s.box.outline,
      (b, v) => b.writeOutline(v as ElOutline?),
      FieldLerp.outline,
      paint: true,
    ),
    ElTransitionField.aspectRatio: _field(
      (s) => s.aspectRatio,
      (s) => s.box.aspectRatio,
      (b, v) => b.writeAspectRatio(_parseDouble(v)),
      FieldLerp.doubleValue,
      layout: true,
    ),
    ElTransitionField.filter: _field(
      (s) => s.filter,
      (s) => s.box.filter,
      (b, v) => b.writeFilter(v as ElFilter?),
      FieldLerp.filter,
      paint: true,
    ),
    ElTransitionField.backdropFilter: _field(
      (s) => s.backdropFilter,
      (s) => s.box.backdropFilter,
      (b, v) => b.writeBackdropFilter(v as ElFilter?),
      FieldLerp.filter,
      paint: true,
    ),
  };

  /// 内部 index 查表——按 `ElTransitionField.values.index` 直查 spec。
  static final List<FieldSpec?> _byIndex = List<FieldSpec?>.generate(
    ElTransitionField.values.length,
    (i) => fieldSpecs[ElTransitionField.values[i]],
    growable: false,
  );

  /// 热路径 spec 查询——`ElTransitionField` → [FieldSpec] 常数级 index 直查。
  @pragma('vm:prefer-inline')
  static FieldSpec of(ElTransitionField f) {
    final spec = _byIndex[f.index];
    assert(spec != null, 'FieldSpecs.of($f): spec-less field 不应进 cascade/damage/driver 路径。');
    return spec!;
  }

  /// 所有继承字段的集合（isInherited = true）。
  static Set<ElTransitionField> get inheritedFields => inheritedFieldsMask.fields.toSet();

  static FieldMask _maskWhere(bool Function(FieldSpec) predicate) {
    var m = FieldMask.empty;
    for (final entry in fieldSpecs.entries) {
      if (predicate(entry.value)) m = FieldMask.setBit(m, entry.key.index);
    }
    return m;
  }

  /// 无效的自然尺寸倍数视为未声明。
  static double? validFactor(double? value) {
    final valid = value == null || value.isFinite && value >= 0;
    assert(valid, '尺寸因子必须是非负有限数。');
    return valid ? value : null;
  }

  /// 字段集合折叠为跨平台安全位图。
  static FieldMask maskOf(Iterable<ElTransitionField> fields) =>
      fields.fold(FieldMask.empty, (mask, field) => FieldMask.setBit(mask, field.index));
}

/// 全部字段的声明、解析读写、插值与损伤规则。
final fieldSpecs = <ElTransitionField, FieldSpec>{
  ...FieldSpecs._inheritedTextSpecs,
  ...FieldSpecs._inheritedBoxSpecs,
  ...FieldSpecs._boxSpecs,
};

/// 组字段位图 —— bit i 置 1 ⇔ `ElTransitionField.values[i]` 属于该组。
final FieldMask inheritedTextGroupMask = FieldSpecs.maskOf(FieldSpecs._inheritedTextSpecs.keys);
final FieldMask inheritedBoxGroupMask = FieldSpecs.maskOf(FieldSpecs._inheritedBoxSpecs.keys);
final FieldMask boxGroupMask = FieldSpecs.maskOf(FieldSpecs._boxSpecs.keys);

/// 所有继承字段（`FieldSpec.isInherited = true`）的位图。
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
  FieldMask.or(
    FieldMask.bit(ElTransitionField.transform.index),
    FieldMask.bit(ElTransitionField.transformOrigin.index),
  ),
  FieldMask.or(FieldMask.bit(ElTransitionField.clipBehavior.index), FieldMask.bit(ElTransitionField.clipPath.index)),
);

/// 影响「文本排版」的字段位图（inheritedText / inheritedBox 两组内 damage
/// 含 layout 位的字段）。
final FieldMask textLayoutAffectingMask = FieldMask.and(
  FieldMask.or(inheritedTextGroupMask, inheritedBoxGroupMask),
  layoutAffectingMask,
);

/// 按字段顺序读取位图，避免内部传播往返构造 Set。
extension StyleFieldMask on FieldMask {
  /// 枚举已设置的字段。
  Iterable<ElTransitionField> get fields sync* {
    var remaining = this;
    while (remaining.isNotEmpty) {
      final index = FieldMask.lowestIndex(remaining);
      yield ElTransitionField.values[index];
      remaining = FieldMask.clearBit(remaining, index);
    }
  }
}
