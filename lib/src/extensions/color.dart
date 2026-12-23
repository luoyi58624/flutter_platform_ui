import 'package:flutter/painting.dart';
import 'package:el_dart/extensions.dart' show ElDartDoubleExt;

/// 提供颜色编码、感知亮度、混色与明暗调整。
extension ColorExt on Color {
  static final _hexDigits = RegExp(r'^[0-9a-fA-F]+$');

  /// 解析 [toHex] 输出的 RRGGBB 或 AARRGGBB，允许省略前缀 `#`。
  /// 六位颜色默认为不透明；格式不合法时返回 null。
  static Color? tryParseHex(String value) {
    final hex = value.startsWith('#') ? value.substring(1) : value;
    if ((hex.length != 6 && hex.length != 8) || !_hexDigits.hasMatch(hex)) return null;
    final argb = int.parse(hex, radix: 16);
    return Color(hex.length == 6 ? 0xff000000 | argb : argb);
  }

  /// 判断一个颜色是否是暗色，171 表示常用 warning 色的感知亮度，这个值可以覆盖 Element UI 默认的主题系统
  bool get isDark => hsp <= 171;

  /// 返回一个颜色的感知亮度：0 - 255，0 表示纯黑色，255 表示纯白色，
  /// 参考链接：http://www.w3.org/TR/AERT#color-contrast
  int get hsp =>
      ((r.toColorByte() * 299 + g.toColorByte() * 587 + b.toColorByte() * 114) / 1000).ceilToDouble().toInt();

  /// 检查一个颜色是否为强调色，如果颜色越接近白色、黑色，它将返回 false
  bool get isHighlight {
    final hsp = this.hsp;
    return 78 <= hsp && hsp <= 178;
  }

  /// 根据明亮度获取一个新的颜色，lightness以1为基准，小于1则颜色变暗，大于1则颜色变亮
  Color getLightnessColor(double lightness) {
    final originalColor = HSLColor.fromColor(this);
    final newLightness = originalColor.lightness * lightness;
    final newColor = originalColor.withLightness(newLightness.clamp(0.0, 1.0));
    return newColor.toColor();
  }

  /// 反转红、绿、蓝通道，同时保留透明度
  Color get reversal {
    return Color.fromARGB(a.toColorByte(), 255 - r.toColorByte(), 255 - g.toColorByte(), 255 - b.toColorByte());
  }

  /// 将颜色转成 int
  int get toInt => a.toColorByte() << 24 | r.toColorByte() << 16 | g.toColorByte() << 8 | b.toColorByte() << 0;

  /// Color对象转16进制字符串格式颜色
  /// * hasLeading 是否添加 # 前缀，默认true
  /// * hasAlpha 是否添加透明度，默认false
  String toHex({bool hasLeading = true, bool hasAlpha = false}) =>
      '${hasLeading == true ? '#' : ''}'
      '${hasAlpha == true ? a.toColorByte().toRadixString(16).padLeft(2, '0') : ''}'
      '${r.toColorByte().toRadixString(16).padLeft(2, '0')}'
      '${g.toColorByte().toRadixString(16).padLeft(2, '0')}'
      '${b.toColorByte().toRadixString(16).padLeft(2, '0')}';

  /// 按百分比调整亮度，支持 -100 到 100 之间的小数，正数变亮，负数变暗。
  Color setBrightness(num scale) {
    assert(scale >= -100 && scale <= 100, 'setBrightness 颜色函数 scale 取值范围必须在 -100 ~ 100 之间：$scale');
    if (scale == 0) return this;
    final p = scale / 100;

    return Color.fromARGB(
      a.toColorByte(),
      _applyScale(r.toColorByte(), p),
      _applyScale(g.toColorByte(), p),
      _applyScale(b.toColorByte(), p),
    );
  }

  /// 对颜色的 r、g、b 应用 scale 调整明亮度
  int _applyScale(int v, double p) => p > 0 ? (v + (255 - v) * p).round() : (v * (1 + p)).round();

  /// 将颜色变得更亮
  /// * scale 值越大，颜色越亮，当为负数时，值越小，颜色越暗
  Color brighten(num scale) => setBrightness(scale);

  /// 将颜色变得更暗
  /// * scale 值越大，颜色越深，当为负数时，值越小，颜色越亮
  Color darken(num scale) => setBrightness(-scale);

  /// 将颜色变得深，如果当前颜色是亮色，颜色会变暗，但如果当前颜色是暗色，则颜色会变亮
  /// * scale 为 -100 到 100 之间的百分比，支持小数，值越大，颜色越深
  /// * reversal 是否反转，如果颜色是亮色，则颜色更亮，否则更暗
  /// * lightScale 0 ~ 100，当颜色是亮色时，应用的 scale 值
  /// * darkScale 0 ~ 100，当颜色是暗色时，应用的 scale 值
  Color deepen(num scale, {bool reversal = false, num? lightScale, num? darkScale}) {
    return reversal
        ? (isDark ? darken(darkScale ?? scale) : brighten(lightScale ?? scale))
        : (isDark ? brighten(darkScale ?? scale) : darken(lightScale ?? scale));
  }

  /// 将当前颜色和另一种颜色按一定比例进行混合
  /// * other 与之混合的颜色
  /// * scale 0 ~ 100，比值越小就越接近color1，比值越大就接近color2
  Color mix(Color other, int scale) {
    assert(scale >= 0 && scale <= 100, 'mix 颜色函数 scale 取值范围必须在 0 ~ 100 之间：$scale');
    final p = scale / 100;
    final a = this.a.toColorByte();
    final r = this.r.toColorByte();
    final g = this.g.toColorByte();
    final b = this.b.toColorByte();

    return Color.fromARGB(
      ((other.a.toColorByte() - a) * p + a).round(),
      ((other.r.toColorByte() - r) * p + r).round(),
      ((other.g.toColorByte() - g) * p + g).round(),
      ((other.b.toColorByte() - b) * p + b).round(),
    );
  }
}
