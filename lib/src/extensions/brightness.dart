import 'dart:ui' show Brightness;

/// 明暗模式的判断与切换。
extension BrightnessExt on Brightness {
  /// 是否为暗色模式。
  bool get isDark => this == Brightness.dark;

  /// 是否为亮色模式。
  bool get isLight => this == Brightness.light;

  /// 与当前模式相反的明暗模式。
  Brightness get reverse => isDark ? .light : .dark;
}
