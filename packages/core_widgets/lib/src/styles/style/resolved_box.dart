part of 'resolved.dart';

/// 非继承字段组（27 个字段）：盒模型 + 装饰 + 约束几何 + transform + 视觉补全。
@ElModelGenerator(generateEquality: true)
@immutable
class ResolvedBox with _$ResolvedBox {
  /// 创建实例。
  const ResolvedBox({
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
  static const ResolvedBox initial = ResolvedBox();

  /// 内容宽度（像素）。
  final Dimension? width;

  /// 内容高度（像素）。
  final Dimension? height;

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
  final Border? border;

  /// 圆角。
  final BorderRadiusGeometry? borderRadius;

  /// 自定义裁剪形状。Paint-only，lerp = step（跟 Flutter `ClipPath` 一致）。
  final CustomClipper<Path>? clipPath;

  /// 盒阴影列表。Paint-only。
  final List<BoxShadow>? boxShadow;

  /// 最小宽度约束。
  final Dimension? minWidth;

  /// 最大宽度约束。
  final Dimension? maxWidth;

  /// 最小高度约束。
  final Dimension? minHeight;

  /// 最大高度约束。
  final Dimension? maxHeight;

  /// 透明度（0~1）。Paint-only。
  final double? opacity;

  /// 视觉变换。Paint-only。
  final Transform? transform;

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
  /// **lerp**：[Outline.lerp] 处理 null ↔ value 平滑过渡 ——
  /// width / color alpha / offset 都从 0 渐入 / 渐出（[Outline.zero] 替换 null 侧）。
  final Outline? outline;

  /// 宽高比（width÷height）。Layout。
  final double? aspectRatio;

  /// 自身滤镜（CSS `filter`）。Paint-only。
  final Filter? filter;

  /// backdrop filter（背景模糊，[Filter] 聚合）。Paint-only。
  ///
  /// paint 阶段默认按节点视觉边界裁剪滤镜区域；该裁剪独立于 [clipBehavior]，
  /// 不会裁掉 shadow / border / outline。lerp 同 [filter]。
  final Filter? backdropFilter;
}
