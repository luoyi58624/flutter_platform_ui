part of 'index.dart';

// Material 3 基准紫色方案。公共键同时供基础组件和 Android 组件使用。
final _m3Style = Style(
  vars: {
    // 主题变量
    AndroidVersion: AndroidVersion.m3,
    ThemeType.primary: Color(0xff6750a4),
    ThemeType.secondary: Color(0xff625b71),
    ThemeType.success: Color(0xff226a4b),
    ThemeType.info: Color(0xff285ea7),
    ThemeType.warning: Color(0xff895000),
    ThemeType.error: Color(0xffb3261e),
    Tokens.bgColor: Color(0xfffef7ff),
    Tokens.cardColor: Color(0xfff7f2fa),
    Tokens.dividerColor: Color(0xffcac4d0),
    Tokens.text: const Style(color: .new(0xff1d1b20), iconColor: .new(0xff49454f)),

    // 基础组件
    Tokens.h1: const Style(fontSize: 57, fontWeight: .w400),
    Tokens.h2: const Style(fontSize: 45, fontWeight: .w400),
    Tokens.h3: const Style(fontSize: 36, fontWeight: .w400),
    Tokens.h4: const Style(fontSize: 32, fontWeight: .w400),
    Tokens.h5: const Style(fontSize: 28, fontWeight: .w400),
    Tokens.h6: const Style(fontSize: 24, fontWeight: .w400),
    Tokens.p: const Style(lineHeight: 1.5),
    Tokens.mark: const Style(textBackgroundColor: .new(0x66ffd54f)),
    Tokens.small: const Style(fontSize: 12),
    Tokens.code: const Style(fontFamily: 'monospace', textBackgroundColor: .new(0x206750a4)),
    Tokens.kbd: const Style(
      fontFamily: 'monospace',
      fontSize: 13,
      padding: .symmetric(horizontal: 5, vertical: 1),
      bgColor: .new(0x206750a4),
      border: .all(borderColor: .new(0x66938f99)),
      borderRadius: .all(.circular(6)),
    ),
    Tokens.button: const ButtonThemeData(
      minWidth: 64,
      minHeight: 40,
      blockMinHeight: 48,
      rounded: 20,
      fontSize: 14,
      fontWeight: .w500,
      iconSize: 18,
      bgColor: .new(0xfff7f2fa),
      borderWidth: 1,
      borderColor: .new(0xff79747e),
      padding: .symmetric(horizontal: 24),
    ),
    Tokens.iconButton: const AndroidIconButtonThemeData(
      size: 48,
      iconSize: 24,
      rounded: 20,
      rippleRadius: 20,
      hoverRadius: 20,
    ),

    // 表单
    Tokens.input: const AndroidInputThemeData(filled: true),
    Tokens.checkbox: _choice,
    Tokens.radio: RadioThemeData(
      size: 20,
      style: _choice.copyWith(fontSize: 14, lineHeight: 20 / 14, letterSpacing: .25),
      spacing: 18,
    ),
    Tokens.switchControl: const SwitchThemeData(style: _choice),
    Tokens.slider: SliderThemeData(
      thumbSize: .new(4, 44),
      height: 48,
      trackHeight: 16,
      settleDuration: .new(milliseconds: 120),
      settleCurve: Curves.easeOut,
    ),
    Tokens.picker: const PickerThemeData(
      labelStyle: .new(fontSize: 12, lineHeight: 16 / 12),
      itemStyle: .new(padding: .symmetric(horizontal: 8), fontSize: 16, lineHeight: 1.5),
    ),

    // 导航与容器
    Tokens.tabs: const Style(minWidth: 90, maxWidth: 264, minHeight: 48),
    Tokens.appBar: const AndroidAppBarThemeData(
      style: .new(height: 64, fontSize: 22, lineHeight: 28 / 22, fontWeight: .w400),
      centerTitle: false,
      statusBarShadow: false,
      elevation: 0,
      scrolledUnderElevation: 3,
    ),
    Tokens.bottomTabBar: const Style(height: 80, bgColor: .new(0xfff3edf7)),
    Tokens.groupBox: const GroupBoxThemeData(
      titleStyle: .new(
        padding: .fromLTRB(16, 16, 16, 8),
        fontSize: 14,
        lineHeight: 20 / 14,
        fontWeight: .w500,
        letterSpacing: .1,
      ),
    ),

    // 弹窗与提示
    Tokens.dialog: const Style(
      width: '100%',
      maxWidth: 560,
      bgColor: .new(0xffece6f0),
      borderRadius: .all(.circular(28)),
      clipBehavior: .antiAlias,
      boxShadow: AndroidShadow.popup,
    ),
    Tokens.message: const Style(
      width: '100%',
      maxWidth: 560,
      minHeight: 48,
      fontSize: 14,
      lineHeight: 20 / 14,
      letterSpacing: .25,
      borderRadius: .all(.circular(4)),
      boxShadow: AndroidShadow.popup,
    ),
    Tokens.toast: const Style(
      margin: .only(bottom: 24),
      padding: .symmetric(horizontal: 16, vertical: 12),
      maxWidth: 560,
      widthFactor: 1,
      heightFactor: 1,
      borderRadius: .all(.circular(22)),
      fontSize: 14,
      lineHeight: 20 / 14,
      bgColor: .new(0xff322f35),
      color: .new(0xfff5eff7),
      iconColor: .new(0xfff5eff7),
    ),
    Tokens.tooltip: const TooltipThemeData(
      arrow: false,
      style: .new(
        minWidth: 40,
        maxWidth: 200,
        minHeight: 24,
        borderRadius: .all(.circular(4)),
        fontSize: 12,
        lineHeight: 16 / 12,
        letterSpacing: .4,
        padding: .symmetric(horizontal: 8, vertical: 4),
        bgColor: .new(0xff322f35),
        color: .new(0xfff5eff7),
      ),
    ),
  },
  onDark: .new(
    vars: {
      ThemeType.primary: Color(0xffd0bcff),
      ThemeType.secondary: Color(0xffccc2dc),
      ThemeType.success: Color(0xff8dd6ac),
      ThemeType.info: Color(0xffa9c7ff),
      ThemeType.warning: Color(0xffffb870),
      ThemeType.error: Color(0xfff2b8b5),
      Tokens.bgColor: Color(0xff141218),
      Tokens.cardColor: Color(0xff1d1b20),
      Tokens.dividerColor: Color(0xff49454f),
      Tokens.text: const Style(color: .new(0xffe6e0e9), iconColor: .new(0xffcac4d0)),

      Tokens.button: const ButtonThemeData(bgColor: .new(0xff1d1b20), borderColor: .new(0xff938f99)),
      Tokens.bottomTabBar: const Style(bgColor: .new(0xff211f26)),
      Tokens.dialog: const Style(bgColor: .new(0xff2b2930)),
      Tokens.toast: const Style(bgColor: .new(0xffe6e0e9), color: .new(0xff322f35), iconColor: .new(0xff322f35)),
      Tokens.tooltip: const TooltipThemeData(
        style: .new(bgColor: .new(0xffe6e0e9), color: .new(0xff322f35)),
      ),
    },
  ),
);

/// 没有跨品牌 token 的 M3 色彩角色。亮暗跟随当前 Div，不用底色明暗猜主题。
extension Material3Colors on StyleContext {
  Color get surfaceContainer => isDark ? const .new(0xff211f26) : const .new(0xfff3edf7);
  Color get surfaceContainerHigh => isDark ? const .new(0xff2b2930) : const .new(0xffece6f0);
  Color get surfaceContainerHighest => isDark ? const .new(0xff36343b) : const .new(0xffe6e0e9);
  Color get primaryContainer => isDark ? const .new(0xff4f378b) : const .new(0xffeaddff);
  Color get onPrimaryContainer => isDark ? const .new(0xffeaddff) : const .new(0xff4f378b);
  Color get secondaryContainer => isDark ? const .new(0xff4a4458) : const .new(0xffe8def8);
  Color get onSecondaryContainer => isDark ? const .new(0xffe8def8) : const .new(0xff4a4458);
  Color get outline => isDark ? const .new(0xff938f99) : const .new(0xff79747e);
  Color get inverseSurface => isDark ? const .new(0xffe6e0e9) : const .new(0xff322f35);
  Color get onInverseSurface => isDark ? const .new(0xff322f35) : const .new(0xfff5eff7);

  /// 标准暗色使用对应的 on 色；自定义填色和扩展语义色仍按实际填色选字色。
  Color onFill(Color fill) => switch (fill.toARGB32()) {
    0xffd0bcff => const .new(0xff381e72),
    0xffccc2dc => const .new(0xff332d41),
    0xfff2b8b5 => const .new(0xff601410),
    _ => fill.isDark ? white : black,
  };
}
