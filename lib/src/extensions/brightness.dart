import 'dart:ui' show Brightness;

/// 明暗模式的判断与切换。
extension BrightnessExt on Brightness {
  /// 是否为暗色模式。
  bool get isDark => this == Brightness.dark;

  /// 与当前模式相反的明暗模式。
  Brightness get reverse => isDark ? .light : .dark;
}
