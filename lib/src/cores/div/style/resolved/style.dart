import 'package:el_annotation/el_annotation.dart' show $ElGenUtil, ElModelGenerator;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show CustomClipper;
import 'package:flutter/services.dart' show MouseCursor;

import '../../style.dart';

import '../dimension.dart';
import 'inherited_vars.dart';

part 'style.g.dart';

/// 参与级联的常用文本样式。

@ElModelGenerator(generateEquality: true)
@immutable
class ElInheritedText with _$ElInheritedText {
  /// 创建实例。
  const ElInheritedText({
    this.color,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.fontFamily,
    this.fontFamilyFallback,
    this.lineHeight,
    this.letterSpacing,
    this.wordSpacing,
    this.fontFeatureSettings,
    this.fontVariationSettings,
    this.textAlign,
    this.textShadow,
    this.textGradient,
    this.textDecorationLine,
    this.textDecorationColor,
    this.textDecorationStyle,
    this.textDecorationThickness,
    this.textBackgroundColor,
    this.softWrap,
    this.textOverflow,
    this.maxLines,
  });

  /// 常用文本初值，高级排版默认值由文本引擎消费时补齐。
  static const ElInheritedText initial = ElInheritedText(color: Color(0xff000000), fontSize: 15, lineHeight: 1.2);

  /// 从父节点文本组构造子节点的继承起点。
  ///
  /// [ElInheritedText] 是性能上的 group，不代表组内所有字段都按 CSS 继承。
  /// textDecorationLine / textBackgroundColor / softWrap / textOverflow / maxLines 必须回到
  /// initial；其余字段保留父值。父节点没有声明这些非继承字段时，直接复用父引用，
  /// 保持常见继承路径的 identical 快路径。
  static ElInheritedText fromInheritedParent(ElInheritedText? parent) {
    if (parent == null) return initial;
    if (parent._nonInheritedFieldsAreInitial) return parent;
    return ElInheritedText(
      color: parent.color,
      fontSize: parent.fontSize,
      fontWeight: parent.fontWeight,
      fontStyle: parent.fontStyle,
      fontFamily: parent.fontFamily,
      fontFamilyFallback: parent.fontFamilyFallback,
      lineHeight: parent.lineHeight,
      letterSpacing: parent.letterSpacing,
      wordSpacing: parent.wordSpacing,
      fontFeatureSettings: parent.fontFeatureSettings,
      fontVariationSettings: parent.fontVariationSettings,
      textAlign: parent.textAlign,
      textShadow: parent.textShadow,
      textGradient: parent.textGradient,
      textDecorationColor: parent.textDecorationColor,
      textDecorationStyle: parent.textDecorationStyle,
      textDecorationThickness: parent.textDecorationThickness,
      textDecorationLine: initial.textDecorationLine,
      textBackgroundColor: initial.textBackgroundColor,
      softWrap: initial.softWrap,
      textOverflow: initial.textOverflow,
      maxLines: initial.maxLines,
    );
  }

  bool get _nonInheritedFieldsAreInitial =>
      textDecorationLine == initial.textDecorationLine &&
      textBackgroundColor == initial.textBackgroundColor &&
      softWrap == initial.softWrap &&
      textOverflow == initial.textOverflow &&
      maxLines == initial.maxLines;

  /// 文本色。CSS 继承。
  final Color? color;

  /// 字号。CSS 继承。
  final double? fontSize;

  /// 字重。CSS 继承。保持强类型（`fontWeight: .w500` 点简写依赖类型上下文）。
  final FontWeight? fontWeight;

  /// 字形。CSS 继承。
  final FontStyle? fontStyle;

  /// 字体族。CSS 继承。
  final String? fontFamily;

  /// 字体回退。CSS 继承。
  final List<String>? fontFamilyFallback;

  /// 行高倍数。CSS 继承。
  final double? lineHeight;

  /// 字符间距。CSS 继承。
  final double? letterSpacing;

  /// 单词间距。CSS 继承。
  final double? wordSpacing;

  /// OpenType 字体特性。CSS 继承。
  final List<FontFeature>? fontFeatureSettings;

  /// Variable Font 可变轴值。CSS 继承。
  /// 保留声明值，最终文字样式不额外调整轴值。
  final List<FontVariation>? fontVariationSettings;

  /// 文本对齐。CSS 继承。
  final TextAlign? textAlign;

  /// 文本阴影列表。CSS 继承。
  final List<Shadow>? textShadow;

  /// 文字渐变（CSS `background-clip: text` 等价，一等字段替代 ShaderMask /
  /// foreground 手工方案）。按 color
  /// 族口径继承（rich inline 子段与嵌套 El 文本延续渐变）。
  final Gradient? textGradient;

  /// 文本装饰。CSS 不继承。
  final TextDecoration? textDecorationLine;

  /// 装饰线颜色。CSS 继承。
  final Color? textDecorationColor;

  /// 装饰线样式。CSS 继承。
  final TextDecorationStyle? textDecorationStyle;

  /// 装饰线粗细。CSS 继承。
  final double? textDecorationThickness;

  /// 文本背景色。CSS 不继承。
  final Color? textBackgroundColor;

  /// 是否允许软换行。CSS 不继承。
  final bool? softWrap;

  /// 文本溢出策略。CSS 不继承。
  final TextOverflow? textOverflow;

  /// 最大行数。CSS 不继承。
  final int? maxLines;

  /// 字段值参与结构相等，列表按元素比较。
}

/// 非文本继承字段组（5 个字段）：direction / cursor / pointerEvents /
/// iconSize / iconColor。
@ElModelGenerator(generateEquality: true)
@immutable
class ElInheritedBox with _$ElInheritedBox {
  /// 创建实例。
  const ElInheritedBox({this.direction, this.cursor, this.pointerEvents, this.iconSize, this.iconColor});

  /// 全 null 初值（iconSize / iconColor 除外——图标 glyph 有独立默认，
  /// 不回落文本通道）。
  static const ElInheritedBox initial = ElInheritedBox(iconSize: 24, iconColor: Color(0xff909399));

  /// 文本方向（LTR / RTL）。CSS 继承。
  final TextDirection? direction;

  /// 鼠标光标。CSS 继承。
  final MouseCursor? cursor;

  /// 指针命中行为（CSS `pointer-events` 子集）。CSS 继承；hitTest 期实时读取，
  /// 无 layout / paint damage（变化所在帧结束后 MouseTracker 重命中即生效）。
  final ElPointerEvents? pointerEvents;

  /// 图标字号。CSS 继承。
  final double? iconSize;

  /// 图标颜色。CSS 继承。
  final Color? iconColor;

  /// 字段值参与结构相等，列表按元素比较。
}

/// 非继承字段组（27 个字段）：盒模型 + 装饰 + 约束几何 + transform + 视觉补全。
@ElModelGenerator(generateEquality: true)
@immutable
class ElResolvedBox with _$ElResolvedBox {
  /// 创建实例。
  const ElResolvedBox({
    this.width,
    this.height,
    this.widthFactor,
    this.heightFactor,
    this.bgColor,
    this.padding,
    this.margin,
    this.alignment,
    this.border,
    this.borderRadius,
    this.clipPath,
    this.boxShadow,
    this.minWidth,
    this.maxWidth,
    this.minHeight,
    this.maxHeight,
    this.opacity,
    this.transform,
    this.transformOrigin,
    this.clipBehavior,
    this.gradient,
    this.backgroundImage,
    this.outline,
    this.aspectRatio,
    this.filter,
    this.backdropFilter,
  });

  /// 全 null 初值。
  static const ElResolvedBox initial = ElResolvedBox();

  /// 内容宽度（像素）。
  final ElDimension? width;

  /// 内容高度（像素）。
  final ElDimension? height;

  /// auto 宽度相对自然盒宽的系数；
  final double? widthFactor;

  /// auto 高度相对自然盒高的系数；
  final double? heightFactor;

  /// 节点背景色。Paint 顺序:最底。
  final Color? bgColor;

  /// 内边距。
  final EdgeInsetsGeometry? padding;

  /// 外边距。形态同 [padding]。
  final EdgeInsetsGeometry? margin;

  /// 单 child 在节点内容区内的对齐（Flutter `Container.alignment` 语义）。
  final AlignmentGeometry? alignment;

  /// 边框。
  final ElBorder? border;

  /// 圆角。
  final BorderRadiusGeometry? borderRadius;

  /// 自定义裁剪形状。Paint-only，lerp = step（跟 Flutter `ClipPath` 一致）。
  final CustomClipper<Path>? clipPath;

  /// 盒阴影列表。Paint-only。
  final List<BoxShadow>? boxShadow;

  /// 最小宽度约束。
  final ElDimension? minWidth;

  /// 最大宽度约束。
  final ElDimension? maxWidth;

  /// 最小高度约束。
  final ElDimension? minHeight;

  /// 最大高度约束。
  final ElDimension? maxHeight;

  /// 透明度（0~1）。Paint-only。
  final double? opacity;

  /// 视觉变换。Paint-only。
  final ElTransform? transform;

  /// 变换原点对齐（CSS `transform-origin`）。Paint-only。
  final AlignmentGeometry? transformOrigin;

  /// 裁剪行为。Paint-only。
  final Clip? clipBehavior;

  /// 渐变背景。Paint-only。Paint 顺序：在 backgroundImage 之上。
  ///
  final Gradient? gradient;

  /// 背景图（含 fit/alignment/repeat）。Paint-only。Paint 顺序：在 bgColor 之上、gradient 之下。
  final DecorationImage? backgroundImage;

  /// 描边（CSS outline 聚合：width / color / gradient / offset / position）。
  /// Paint-only。**永远不占 layout**。
  ///
  /// **lerp**：[ElOutline.lerp] 处理 null ↔ value 平滑过渡 ——
  /// width / color alpha / offset 都从 0 渐入 / 渐出（[ElOutline.zero] 替换 null 侧）。
  final ElOutline? outline;

  /// 宽高比（width÷height）。Layout。
  final double? aspectRatio;

  /// 自身滤镜（CSS `filter`）。Paint-only。
  final ElFilter? filter;

  /// backdrop filter（背景模糊，[ElFilter] 聚合）。Paint-only。
  ///
  /// paint 阶段默认按节点视觉边界裁剪滤镜区域；该裁剪独立于 [clipBehavior]，
  /// 不会裁掉 shadow / border / outline。lerp 同 [filter]。
  final ElFilter? backdropFilter;

  /// 字段值参与结构相等，列表按元素比较。
}

/// 级联结果：继承字段共享父级引用，盒字段始终属于当前节点。
@immutable
class ElResolvedStyle {
  const ElResolvedStyle({
    required this.inheritedText,
    required this.inheritedBox,
    required this.box,
    this.inheritedVars = ElInheritedVars.empty,
  });

  /// 根节点的默认样式。
  static const initial = ElResolvedStyle(
    inheritedText: ElInheritedText.initial,
    inheritedBox: ElInheritedBox.initial,
    box: ElResolvedBox.initial,
  );

  /// 文本继承字段。
  final ElInheritedText inheritedText;

  /// 光标、方向与图标等继承字段。
  final ElInheritedBox inheritedBox;

  /// 当前节点的盒模型与装饰字段。
  final ElResolvedBox box;

  /// 后代共享的有效变量表。
  final ElInheritedVars inheritedVars;

  /// 当前节点可供通用绘制与构建使用的颜色。
  Color? get currentColor => inheritedText.color;

  /// 判断供后代共享的字段组引用是否变化。
  bool inheritedValuesDiffer(ElResolvedStyle other) =>
      !identical(inheritedText, other.inheritedText) ||
      !identical(inheritedBox, other.inheritedBox) ||
      !identical(inheritedVars, other.inheritedVars);

  /// 替换已发生变化的字段组。
  ElResolvedStyle copyWith({
    ElInheritedText? inheritedText,
    ElInheritedBox? inheritedBox,
    ElResolvedBox? box,
    ElInheritedVars? inheritedVars,
  }) => ElResolvedStyle(
    inheritedText: inheritedText ?? this.inheritedText,
    inheritedBox: inheritedBox ?? this.inheritedBox,
    box: box ?? this.box,
    inheritedVars: inheritedVars ?? this.inheritedVars,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElResolvedStyle &&
          inheritedText == other.inheritedText &&
          inheritedBox == other.inheritedBox &&
          box == other.box &&
          inheritedVars == other.inheritedVars;
  @override
  int get hashCode => Object.hash(inheritedText, inheritedBox, box, inheritedVars);
}
