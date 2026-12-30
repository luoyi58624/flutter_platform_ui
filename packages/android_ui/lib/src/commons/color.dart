import 'package:flutter/painting.dart';

/// 可直接用作 [Color]，也可通过下标取得任意深浅的 Material 2 色阶。
final class AndroidColor extends Color {
  AndroidColor._(Color base, this._stops) : super(base.toARGB32());

  // 仅保留按色阶升序排列的设计锚点，不缓存任意输入值。
  final Map<int, Color> _stops;

  /// 0 为白色，1000 为黑色，保留基色透明度。支持小数，例如 AndroidColors.blue[347.5]。
  Color operator [](num level) {
    if (!(level >= 0 && level <= 1000)) {
      throw RangeError.range(level, 0, 1000, 'level');
    }
    final exact = _stops[level];
    if (exact != null) return exact;

    var lower = 0;
    for (final upper in _stops.keys) {
      if (upper > level) {
        final fraction = (level - lower) / (upper - lower);
        return Color.lerp(_stops[lower], _stops[upper], fraction)!;
      }
      lower = upper;
    }
    return _stops[1000]!;
  }

  Color get shade50 => this[50];
  Color get shade100 => this[100];
  Color get shade200 => this[200];
  Color get shade300 => this[300];
  Color get shade400 => this[400];
  Color get shade500 => this[500];
  Color get shade600 => this[600];
  Color get shade700 => this[700];
  Color get shade800 => this[800];
  Color get shade900 => this[900];
}

/// Material 2 色板。以本地定义的 500 和 A200 为基色，首次访问时生成其余色阶。
abstract final class AndroidColors {
  static const transparent = Color(0x00000000);
  static const black = Color(0xff000000);
  static const black87 = Color(0xdd000000);
  static const black54 = Color(0x8a000000);
  static const black45 = Color(0x73000000);
  static const black38 = Color(0x61000000);
  static const black26 = Color(0x42000000);
  static const black12 = Color(0x1f000000);
  static const white = Color(0xffffffff);
  static const white70 = Color(0xb3ffffff);
  static const white60 = Color(0x99ffffff);
  static const white54 = Color(0x8affffff);
  static const white38 = Color(0x62ffffff);
  static const white30 = Color(0x4dffffff);
  static const white24 = Color(0x3dffffff);
  static const white12 = Color(0x1fffffff);
  static const white10 = Color(0x1affffff);

  static final red = fromColor(const Color(0xfff44336));
  static final pink = fromColor(const Color(0xffe91e63));
  static final purple = fromColor(const Color(0xff9c27b0));
  static final deepPurple = fromColor(const Color(0xff673ab7));
  static final indigo = fromColor(const Color(0xff3f51b5));
  static final blue = fromColor(const Color(0xff2196f3));
  static final lightBlue = fromColor(const Color(0xff03a9f4));
  static final cyan = fromColor(const Color(0xff00bcd4));
  static final teal = fromColor(const Color(0xff009688));
  static final green = fromColor(const Color(0xff4caf50));
  static final lightGreen = fromColor(const Color(0xff8bc34a));
  static final lime = fromColor(const Color(0xffcddc39));
  static final yellow = fromColor(const Color(0xffffeb3b));
  static final amber = fromColor(const Color(0xffffc107));
  static final orange = fromColor(const Color(0xffff9800));
  static final deepOrange = fromColor(const Color(0xffff5722));
  static final brown = fromColor(const Color(0xff795548));
  static final grey = fromColor(const Color(0xff9e9e9e));
  static final blueGrey = fromColor(const Color(0xff607d8b));

  /// 可用于主题的主色列表，不包含中性灰。
  static final List<AndroidColor> primaries = List.unmodifiable([
    red,
    pink,
    purple,
    deepPurple,
    indigo,
    blue,
    lightBlue,
    cyan,
    teal,
    green,
    lightGreen,
    lime,
    yellow,
    amber,
    orange,
    deepOrange,
    brown,
    blueGrey,
  ]);

  static final redAccent = _accent(const Color(0xffff5252));
  static final pinkAccent = _accent(const Color(0xffff4081));
  static final purpleAccent = _accent(const Color(0xffe040fb));
  static final deepPurpleAccent = _accent(const Color(0xff7c4dff));
  static final indigoAccent = _accent(const Color(0xff536dfe));
  static final blueAccent = _accent(const Color(0xff448aff));
  static final lightBlueAccent = _accent(const Color(0xff40c4ff));
  static final cyanAccent = _accent(const Color(0xff18ffff));
  static final tealAccent = _accent(const Color(0xff64ffda));
  static final greenAccent = _accent(const Color(0xff69f0ae));
  static final lightGreenAccent = _accent(const Color(0xffb2ff59));
  static final limeAccent = _accent(const Color(0xffeeff41));
  static final yellowAccent = _accent(const Color(0xffffff00));
  static final amberAccent = _accent(const Color(0xffffd740));
  static final orangeAccent = _accent(const Color(0xffffab40));
  static final deepOrangeAccent = _accent(const Color(0xffff6e40));

  static final List<AndroidColor> accents = List.unmodifiable([
    redAccent,
    pinkAccent,
    purpleAccent,
    deepPurpleAccent,
    indigoAccent,
    blueAccent,
    lightBlueAccent,
    cyanAccent,
    tealAccent,
    greenAccent,
    lightGreenAccent,
    limeAccent,
    yellowAccent,
    amberAccent,
    orangeAccent,
    deepOrangeAccent,
  ]);

  /// 以输入色为 500，生成支持连续取色的色板。
  static AndroidColor fromColor(Color color) {
    final base = Color(color.toARGB32());
    final dark = _darkEnd(base);
    final neutral = base.r == base.g && base.g == base.b;
    final light = neutral
        ? const {50: .05, 100: .10, 200: .18, 300: .32, 400: .67}
        : const {50: .12, 100: .30, 200: .50, 300: .70, 400: .85};
    final deep = neutral
        ? const {600: .33, 700: .49, 800: .75, 900: 1.0}
        : const {600: .18, 700: .42, 800: .66, 900: 1.0};
    final paper = white.withValues(alpha: base.a);
    return AndroidColor._(base, {
      0: paper,
      for (final entry in light.entries) entry.key: Color.lerp(paper, base, entry.value)!,
      500: base,
      for (final entry in deep.entries) entry.key: Color.lerp(base, dark, entry.value)!,
      1000: black.withValues(alpha: base.a),
    });
  }

  // 强调色按 Material 的 A200 定位，保留 A100、A400 和 A700 三个派生档。
  static AndroidColor _accent(Color color) {
    final base = Color(color.toARGB32());
    final dark = _darkEnd(base);
    return AndroidColor._(base, {
      0: white,
      100: Color.lerp(white, base, .65)!,
      200: base,
      400: Color.lerp(base, dark, .35)!,
      700: Color.lerp(base, dark, .75)!,
      900: dark,
      1000: black,
    });
  }

  // 深色端按色系调节色相与明度。黄橙向暖红过渡，蓝紫向靛蓝过渡；
  // 低饱和色保留朝向，灰色仅降低明度，不引入色偏。
  static Color _darkEnd(Color base) {
    final hsv = HSVColor.fromColor(base);
    final saturation = hsv.saturation;
    final (shift, brightness) = switch (hsv.hue) {
      _ when saturation == 0 => (0.0, .21),
      _ when saturation < .5 => (0.0, .44),
      >= 25 && < 60 => (-hsv.hue * .45, .95),
      >= 60 && < 80 => (-10.0, .60),
      >= 80 && < 155 => (6.0, .54),
      >= 155 && < 195 => (-4.0, .49),
      >= 195 && < 245 => (8.0, .66),
      >= 245 && < 305 => (-16.0, .79),
      >= 305 && < 355 => (-10.0, .59),
      _ => (-3.0, .75),
    };
    return HSVColor.fromAHSV(
      hsv.alpha,
      (hsv.hue + shift) % 360,
      saturation + saturation * (1 - saturation) * .5,
      hsv.value * brightness,
    ).toColor();
  }
}
