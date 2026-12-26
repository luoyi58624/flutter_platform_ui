part of 'style.dart';

/// 边框线型（CSS `border-style` 常用子集）。
///
/// 替代 Flutter [flutter.BorderStyle]（只有 solid/none，装不下虚线）。统一 dashed / dotted
/// 边框的分段几何按中心线轮廓缓存为 dash [Path]，轮廓不变（如纯颜色过渡）时
/// 直接复用，每帧只发一条 drawPath——线型不改变边框的几何/布局语义（border
/// 恒 paint-only）。
enum BorderStyle {
  /// 实线（默认）。
  solid,

  /// 虚线：dash ≈ 3×width、间隔 ≈ 3×width，按周长（闭环）/段长（单边）微调
  /// 整数段数避免接缝与断头。
  dashed,

  /// 点线：圆点直径 = width、中心距 ≈ 2×width（round cap 成圆）。
  dotted,

  /// 不绘制。
  none,
}

/// 自研边框单边值类型（[Border] 的组成单元）。
@immutable
class BorderSide {
  /// 创建单边。
  const BorderSide({
    this.borderWidth = 1.0,
    this.borderColor = const Color(0xFF000000),
    this.borderStyle = BorderStyle.solid,
  });

  /// 无边 sentinel（borderStyle = none，paint 跳过）。
  static const BorderSide none = BorderSide(borderWidth: 0.0, borderStyle: BorderStyle.none);

  /// 边宽。
  final double? borderWidth;

  /// 边色。直接使用 Color 值。
  final Color? borderColor;

  /// 边样式。[BorderStyle.none] = 不绘制。
  final BorderStyle borderStyle;

  /// 消费点解析边宽到像素。
  double resolveWidth() => borderWidth ?? 0;

  /// 副本。
  BorderSide copyWith({double? borderWidth, Color? borderColor, BorderStyle? borderStyle}) {
    return BorderSide(
      borderWidth: borderWidth ?? this.borderWidth,
      borderColor: borderColor ?? this.borderColor,
      borderStyle: borderStyle ?? this.borderStyle,
    );
  }

  static BorderSide lerp(BorderSide a, BorderSide b, double t) {
    if (identical(a, b)) return a;
    return BorderSide(
      borderWidth: a.borderWidth != null && b.borderWidth != null
          ? lerpDouble(a.borderWidth, b.borderWidth, t)
          : (t < 0.5 ? a.borderWidth : b.borderWidth),
      borderColor: a.borderColor != null && b.borderColor != null
          ? PremulColor.lerp(a.borderColor, b.borderColor, t)
          : (t < 0.5 ? a.borderColor : b.borderColor),
      borderStyle: t < 0.5 ? a.borderStyle : b.borderStyle,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BorderSide &&
        other.borderWidth == borderWidth &&
        other.borderColor == borderColor &&
        other.borderStyle == borderStyle;
  }

  @override
  int get hashCode => Object.hash(BorderSide, borderWidth, borderColor, borderStyle);

  @override
  String toString() =>
      'BorderSide(borderWidth: $borderWidth, borderColor: $borderColor, borderStyle: ${borderStyle.name})';
}

/// 边框与轮廓相对视觉盒的绘制位置，始终不占布局空间。
enum BorderAlign {
  /// 完全落盒内（Border 默认）：外缘贴盒边缘、带宽向盒内铺。CSS/Element 观感，
  /// 且绝不会被紧贴的后绘制兄弟背景盖掉（2026-07-16 裁决改默认的动因）。
  inside,

  /// 骑盒边缘中心线：半宽出盒。出盒部分可能被紧贴的后绘制兄弟盖掉，
  /// 慎用于与邻居零间距的布局。
  center,

  /// 完全落盒外：内缘贴盒边缘、带宽向盒外铺（outline 观感）。同样可能
  /// 被后绘制兄弟盖掉。
  outside,
}

/// 四边独立或统一声明的边框，支持实线、虚线和点线。
@immutable
class Border {
  /// 四边独立声明。未传的边为 [BorderSide.none]。
  const Border.only({
    BorderSide borderTop = BorderSide.none,
    BorderSide borderRight = BorderSide.none,
    BorderSide borderBottom = BorderSide.none,
    BorderSide borderLeft = BorderSide.none,
    BorderAlign align = BorderAlign.inside,
  }) : this._((borderTop, borderRight, borderBottom, borderLeft), null, align);

  /// 四边统一声明；保存原始值，让构造保持 const。
  const Border.all({
    double? borderWidth = 1.0,
    Color? borderColor = const Color(0xFF000000),
    BorderStyle borderStyle = BorderStyle.solid,
    BorderAlign align = BorderAlign.inside,
  }) : this._(null, (borderWidth, borderColor, borderStyle), align);

  /// 从单边构造四边统一边框。
  const Border.fromSide(BorderSide side, {BorderAlign align = BorderAlign.inside})
    : this._((side, side, side, side), null, align);

  /// 对称声明：horizontal = borderTop+borderBottom，vertical = borderLeft+borderRight（对齐
  /// [flutter.Border.symmetric] 语义）。
  const Border.symmetric({
    BorderSide horizontal = BorderSide.none,
    BorderSide vertical = BorderSide.none,
    BorderAlign align = BorderAlign.inside,
  }) : this._((horizontal, vertical, horizontal, vertical), null, align);

  const Border._(this._sides, this._uniform, this.align);

  final (BorderSide, BorderSide, BorderSide, BorderSide)? _sides;
  final (double?, Color?, BorderStyle)? _uniform;
  static final _uniformSides = Expando<BorderSide>();

  /// 摆位（inside / center / outside），整框统一，默认 inside。
  final BorderAlign align;

  BorderSide get _uniformSide =>
      _uniformSides[this] ??= BorderSide(borderWidth: _uniform!.$1, borderColor: _uniform.$2, borderStyle: _uniform.$3);

  /// 上边。
  BorderSide get borderTop => _sides?.$1 ?? _uniformSide;

  /// 右边。
  BorderSide get borderRight => _sides?.$2 ?? _uniformSide;

  /// 下边。
  BorderSide get borderBottom => _sides?.$3 ?? _uniformSide;

  /// 左边。
  BorderSide get borderLeft => _sides?.$4 ?? _uniformSide;

  /// 四边等值（paint uniform 快路径判据，对齐 [flutter.Border.isUniform] 心智）。
  bool get isUniform =>
      _sides == null || (borderTop == borderRight && borderTop == borderBottom && borderTop == borderLeft);

  flutter.Border? resolveToFlutterBorder() {
    flutter.BorderSide sideOf(BorderSide s) {
      if (s.borderStyle == BorderStyle.none) return flutter.BorderSide.none;
      final c = s.borderColor;
      return flutter.BorderSide(width: s.resolveWidth(), color: c ?? const Color(0xFF000000));
    }

    return flutter.Border(
      top: sideOf(borderTop),
      right: sideOf(borderRight),
      bottom: sideOf(borderBottom),
      left: sideOf(borderLeft),
    );
  }

  /// 副本。
  Border copyWith({
    BorderSide? borderTop,
    BorderSide? borderRight,
    BorderSide? borderBottom,
    BorderSide? borderLeft,
    BorderAlign? align,
  }) {
    return Border.only(
      borderTop: borderTop ?? this.borderTop,
      borderRight: borderRight ?? this.borderRight,
      borderBottom: borderBottom ?? this.borderBottom,
      borderLeft: borderLeft ?? this.borderLeft,
      align: align ?? this.align,
    );
  }

  /// 值级插值：null 侧 step（多 side 场景无通用零值替换，沿用旧
  /// `FieldLerp.border` 的 step 兜底口径，完成态由 driver 写回）；align 是
  /// 离散枚举，step。两端都是统一边框时只插值一条边，四边共享结果。
  static Border? lerp(Border? a, Border? b, double t) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    if (a.isUniform && b.isUniform) {
      return Border.fromSide(BorderSide.lerp(a.borderTop, b.borderTop, t), align: t < 0.5 ? a.align : b.align);
    }
    return Border.only(
      borderTop: BorderSide.lerp(a.borderTop, b.borderTop, t),
      borderRight: BorderSide.lerp(a.borderRight, b.borderRight, t),
      borderBottom: BorderSide.lerp(a.borderBottom, b.borderBottom, t),
      borderLeft: BorderSide.lerp(a.borderLeft, b.borderLeft, t),
      align: t < 0.5 ? a.align : b.align,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Border) return false;
    if (other.align != align) return false;
    // 同为统一边框时直接比较原始值。
    if (_sides == null && other._sides == null) {
      return _uniform == other._uniform;
    }
    return other.borderTop == borderTop &&
        other.borderRight == borderRight &&
        other.borderBottom == borderBottom &&
        other.borderLeft == borderLeft;
  }

  @override
  int get hashCode => Object.hash(Border, borderTop, borderRight, borderBottom, borderLeft, align);

  @override
  String toString() =>
      'Border(borderTop: $borderTop, borderRight: $borderRight, borderBottom: $borderBottom, borderLeft: $borderLeft, align: $align)';
}
