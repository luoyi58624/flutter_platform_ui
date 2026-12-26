part of 'style.dart';

/// 轮廓描边，聚合宽度、颜色、渐变、偏移与扩散方式。
///
/// 默认向外扩散；调整宽度、颜色与偏移时共享同一条样式过渡。
@immutable
class Outline {
  /// 创建。所有字段都有合理默认值，最少声明 `Outline(outlineColor: ..., outlineWidth: ...)`。
  const Outline({
    this.outlineWidth = 0,
    this.outlineColor = const Color(0xFF000000),
    this.outlineStyle = BorderStyle.solid,
    this.gradient,
    this.outlineOffset = 0,
    this.align = BorderAlign.outside,
  });

  /// 视觉零值 —— 完全等价"未声明 outline"。
  ///
  /// **作用**：[lerp] 在单侧 null 时把 null 替换成 [zero]，让 outlineWidth / outlineColor alpha
  /// 都从 0 平滑过渡到目标值（避免硬切）。
  static const Outline zero = Outline(outlineWidth: 0, outlineColor: Color(0x00000000));

  /// 描边宽度。`num`。解析后 `outlineWidth <= 0` 时 paint pipeline 早退
  /// （零开销）。
  final double? outlineWidth;

  /// 描边纯色。直接使用 Color 值。
  /// 当 [gradient] 非 null 时被忽略。
  final Color? outlineColor;

  /// 轮廓线型，默认实线；支持虚线、点线，none 不绘制。
  final BorderStyle outlineStyle;

  /// 渐变描边。非 null 时 paint 走 `Paint.shader`，覆盖 [outlineColor]。
  ///
  /// 典型用法：彩虹 ring / 品牌渐变 focus 高亮。
  final Gradient? gradient;

  /// 描边与 box 边界的距离（CSS `outline-offset` 对应）。`num`。
  final double? outlineOffset;

  /// 扩散方式：向内、居中或向外；默认向外，偏移仍按向外为正计算。
  final BorderAlign align;

  /// 消费点解析 [outlineWidth] 到像素。
  double resolveWidth() => outlineWidth ?? 0;

  /// 消费点解析 [outlineOffset] 到像素。未声明时使用 0。
  double resolveOffset() => outlineOffset ?? 0;

  /// 副本工厂（手写 copyWith，不依赖 generator）。
  Outline copyWith({
    double? outlineWidth,
    Color? outlineColor,
    BorderStyle? outlineStyle,
    Object? gradient = _sentinel,
    double? outlineOffset,
    BorderAlign? align,
  }) {
    return Outline(
      outlineWidth: outlineWidth ?? this.outlineWidth,
      outlineColor: outlineColor ?? this.outlineColor,
      outlineStyle: outlineStyle ?? this.outlineStyle,
      gradient: identical(gradient, _sentinel) ? this.gradient : gradient as Gradient?,
      outlineOffset: outlineOffset ?? this.outlineOffset,
      align: align ?? this.align,
    );
  }

  static double? _lerpNumSlot(double? a, double? b, double t) {
    if (a != null && b != null) return lerpDouble(a, b, t);
    return t < 0.5 ? a : b;
  }

  static Color? _lerpColorSlot(Color? a, Color? b, double t) {
    if (a != null && b != null) return PremulColor.lerp(a, b, t)!;
    return t < 0.5 ? a : b;
  }

  /// 平滑插值。
  static Outline? lerp(Outline? a, Outline? b, double t) {
    if (identical(a, b)) return a;
    if (a == null && b == null) return null;
    // 显隐过渡的零值沿用有效端的扩散方式和线型，避免途中切换。
    final from = a ?? zero;
    final to = b ?? zero;
    return Outline(
      outlineWidth: _lerpNumSlot(from.outlineWidth, to.outlineWidth, t),
      outlineColor: _lerpColorSlot(from.outlineColor, to.outlineColor, t),
      outlineStyle: a == null
          ? to.outlineStyle
          : b == null
          ? from.outlineStyle
          : (t < .5 ? from.outlineStyle : to.outlineStyle),
      gradient: Gradient.lerp(from.gradient, to.gradient, t),
      outlineOffset: _lerpNumSlot(from.outlineOffset, to.outlineOffset, t),
      align: a == null
          ? to.align
          : b == null
          ? from.align
          : (t < .5 ? from.align : to.align),
    );
  }

  /// 按轮廓中心线调整圆角；向外自适应扩展，向内收缩并限制为非负值。
  BorderRadius extrudeRadius(BorderRadius boxRadius, {required double resolvedWidth, required double resolvedOffset}) {
    final r = boxRadius.resolve(TextDirection.ltr);
    final d = _extrusionDistance(resolvedWidth, resolvedOffset);
    if (d == 0) return boxRadius;
    Radius shift(Radius v) {
      final newX = _adaptiveExtrude(v.x, d);
      final newY = _adaptiveExtrude(v.y, d);
      return Radius.elliptical(newX, newY);
    }

    return BorderRadius.only(
      topLeft: shift(r.topLeft),
      topRight: shift(r.topRight),
      bottomLeft: shift(r.bottomLeft),
      bottomRight: shift(r.bottomRight),
    );
  }

  /// ring 中心相对 box 外缘的距离。
  double _extrusionDistance(double w, double o) =>
      o +
      switch (align) {
        BorderAlign.inside => -w / 2,
        BorderAlign.center => 0,
        BorderAlign.outside => w / 2,
      };

  static double _adaptiveExtrude(double r, double d) {
    if (r <= 0) return 0;
    if (d < 0) return math.max(0, r + d);
    // 自适应衰减：r 越小越压抑增量，r 越大越接近 CSS 标准 (r+d)
    final blend = r / (r + d.abs() / 2);
    return r + d * blend;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Outline &&
        outlineWidth == other.outlineWidth &&
        outlineColor == other.outlineColor &&
        outlineStyle == other.outlineStyle &&
        gradient == other.gradient &&
        outlineOffset == other.outlineOffset &&
        align == other.align;
  }

  @override
  int get hashCode => Object.hash(outlineWidth, outlineColor, outlineStyle, gradient, outlineOffset, align);

  @override
  String toString() =>
      'Outline(outlineWidth: $outlineWidth, outlineColor: $outlineColor, outlineStyle: $outlineStyle, '
      'gradient: $gradient, outlineOffset: $outlineOffset, align: $align)';
}

const Object _sentinel = Object();
