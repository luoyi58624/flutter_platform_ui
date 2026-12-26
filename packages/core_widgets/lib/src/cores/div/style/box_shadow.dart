import 'dart:math' as math;
import 'dart:ui' show BlurStyle, Color, Offset;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart' as flutter show BoxShadow;

import '../../../styles/style.dart' show PremulColor, Style;

/// 支持 CSS 内阴影的 [flutter.BoxShadow] 兼容扩展。
///
/// 可直接放入 [Style.boxShadow] 的 `List<flutter.BoxShadow>`，因此既有 Flutter
/// [flutter.BoxShadow] 调用无需迁移。`inset: true` 时阴影在盒子背景之上、内容之前
/// 绘制，并严格裁剪到当前盒子的圆角边界内。
@immutable
class BoxShadow extends flutter.BoxShadow {
  /// 创建盒阴影，inset 控制绘制在盒内或盒外。
  const BoxShadow({
    super.color,
    super.offset,
    super.blurRadius,
    super.spreadRadius,
    super.blurStyle,
    this.inset = false,
  });

  /// 是否按 CSS inset shadow 语义绘制。
  final bool inset;

  @override
  BoxShadow copyWith({
    Color? color,
    Offset? offset,
    double? blurRadius,
    double? spreadRadius,
    BlurStyle? blurStyle,
    bool? inset,
  }) {
    return BoxShadow(
      color: color ?? this.color,
      offset: offset ?? this.offset,
      blurRadius: blurRadius ?? this.blurRadius,
      spreadRadius: spreadRadius ?? this.spreadRadius,
      blurStyle: blurStyle ?? this.blurStyle,
      inset: inset ?? this.inset,
    );
  }

  @override
  BoxShadow scale(double factor) {
    return BoxShadow(
      color: color,
      offset: offset * factor,
      blurRadius: blurRadius * factor,
      spreadRadius: spreadRadius * factor,
      blurStyle: blurStyle,
      inset: inset,
    );
  }

  /// 对 [flutter.BoxShadow] 和 [BoxShadow] 都适用的插值；inset 是离散属性，动画中点切换。
  ///
  /// color 分量覆盖为 [PremulColor.lerp]（预乘 alpha）：阴影色几乎总是半透明，
  /// Flutter [flutter.BoxShadow.lerp] 的直通道插值在 alpha 差异大的两端间会产生偏暗
  /// 中间帧。几何分量（offset / blur / spread）沿用 Flutter 插值。
  static flutter.BoxShadow? lerp(flutter.BoxShadow? a, flutter.BoxShadow? b, double t) {
    if (identical(a, b)) return a;
    final shadow = flutter.BoxShadow.lerp(a, b, t);
    if (shadow == null) return null;
    // 缺失的阴影层从零尺寸、同色透明端渐入或渐出。
    final color = PremulColor.lerp(a?.color, b?.color, t)!;
    if (a is! BoxShadow && b is! BoxShadow) {
      return flutter.BoxShadow(
        color: color,
        offset: shadow.offset,
        blurRadius: shadow.blurRadius,
        spreadRadius: shadow.spreadRadius,
        blurStyle: shadow.blurStyle,
      );
    }
    final inset = switch ((a, b)) {
      (BoxShadow a, null) => a.inset,
      (null, BoxShadow b) => b.inset,
      (BoxShadow a, BoxShadow b) => t < 0.5 ? a.inset : b.inset,
      (BoxShadow a, _) => t < 0.5 ? a.inset : false,
      (_, BoxShadow b) => t < 0.5 ? false : b.inset,
      _ => false,
    };
    return BoxShadow(
      color: color,
      offset: shadow.offset,
      blurRadius: shadow.blurRadius,
      spreadRadius: shadow.spreadRadius,
      blurStyle: shadow.blurStyle,
      inset: inset,
    );
  }

  /// 保留 [BoxShadow.inset] 的阴影列表插值。
  static List<flutter.BoxShadow>? lerpList(List<flutter.BoxShadow>? a, List<flutter.BoxShadow>? b, double t) {
    if (identical(a, b)) return a;
    a ??= const <flutter.BoxShadow>[];
    b ??= const <flutter.BoxShadow>[];
    final commonLength = math.min(a.length, b.length);
    return <flutter.BoxShadow>[
      for (var i = 0; i < commonLength; i++) lerp(a[i], b[i], t)!,
      for (var i = commonLength; i < a.length; i++) lerp(a[i], null, t)!,
      for (var i = commonLength; i < b.length; i++) lerp(null, b[i], t)!,
    ];
  }

  @override
  bool operator ==(Object other) => other is BoxShadow && super == other && inset == other.inset;

  @override
  int get hashCode => Object.hash(super.hashCode, inset);

  @override
  String toString() => '${super.toString()}, inset: $inset';
}
