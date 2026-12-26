part of 'style.dart';

/// CSS 对齐的预乘 alpha（premultiplied alpha）颜色插值。
abstract final class PremulColor {
  /// 按预乘 alpha 插值两个颜色；单侧 null 视为同色全透明。
  static Color? lerp(Color? a, Color? b, double t) {
    if (a == null && b == null) return null;
    a ??= b!.withValues(alpha: 0.0);
    b ??= a.withValues(alpha: 0.0);
    if (identical(a, b)) return a;
    if (a.colorSpace != b.colorSpace) return Color.lerp(a, b, t);
    final wa = a.a * (1.0 - t);
    final wb = b.a * t;
    final alpha = wa + wb;
    if (alpha <= 0.0) return Color.lerp(a, b, t);
    return Color.from(
      alpha: alpha.clamp(0.0, 1.0),
      red: ((a.r * wa + b.r * wb) / alpha).clamp(0.0, 1.0),
      green: ((a.g * wa + b.g * wb) / alpha).clamp(0.0, 1.0),
      blue: ((a.b * wa + b.b * wb) / alpha).clamp(0.0, 1.0),
      colorSpace: a.colorSpace,
    );
  }
}
