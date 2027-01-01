part of 'index.dart';

final _m2Style = Style(
  vars: {
    // 主题变量
    AndroidVersion: AndroidVersion.m2,
    ThemeType.primary: Color(0xff6200ee),
    ThemeType.secondary: Color(0xff6200ee),
    ThemeType.success: AndroidColors.green,
    ThemeType.info: AndroidColors.grey,
    ThemeType.warning: AndroidColors.orange,
    ThemeType.error: Color(0xffb00020),
    // 无投影的平面卡片也要能与页面底色区分。
    Tokens.bgColor: Color(0xfff5f5f5),
    Tokens.cardColor: Color(0xffffffff),
    Tokens.dividerColor: Color(0x18000000),
    Tokens.text: const Style(color: .new(0xff242424), iconColor: .new(0xff242424)),

    // 基础组件
    Tokens.h1: const Style(fontSize: 96, fontWeight: .w300),
    Tokens.h2: const Style(fontSize: 60, fontWeight: .w300),
    Tokens.h3: const Style(fontSize: 48, fontWeight: .w400),
    Tokens.h4: const Style(fontSize: 34, fontWeight: .w400),
    Tokens.h5: const Style(fontSize: 24, fontWeight: .w400),
    Tokens.h6: const Style(fontSize: 20, fontWeight: .w500),
    Tokens.p: const Style(lineHeight: 1.5),
    Tokens.mark: const Style(textBackgroundColor: .new(0x66ffca28)),
    Tokens.small: const Style(fontSize: 12),
    Tokens.code: const Style(fontFamily: 'monospace', textBackgroundColor: .new(0x1a808080)),
    Tokens.kbd: const Style(
      fontFamily: 'monospace',
      fontSize: 13,
      padding: .symmetric(horizontal: 5, vertical: 1),
      bgColor: .new(0x1a808080),
      border: .all(borderColor: .new(0x66808080)),
      borderRadius: .all(.circular(3)),
    ),
    Tokens.button: const ButtonThemeData(
      minWidth: 64,
      minHeight: 36,
      blockMinHeight: 44,
      rounded: 6,
      fontSize: 14,
      fontWeight: .w500,
      iconSize: 16,
      bgColor: .new(0xffeeeeee),
      borderWidth: 1,
      borderColor: .new(0xff242424),
      padding: .symmetric(horizontal: 16),
    ),
    Tokens.iconButton: const AndroidIconButtonThemeData(
      size: 48,
      iconSize: 24,
      rounded: 24,
      rippleRadius: 32,
      hoverRadius: 24,
    ),

    // 表单
    Tokens.checkbox: _choice,
    Tokens.radio: RadioThemeData(size: 20, style: _choice.copyWith(fontSize: 14), spacing: 18),
    Tokens.switchControl: const SwitchThemeData(style: _choice),
    Tokens.slider: SliderThemeData(
      thumbSize: .square(20),
      height: 48,
      trackHeight: 4,
      settleDuration: .new(milliseconds: 120),
      settleCurve: Curves.easeOut,
    ),
    Tokens.input: const AndroidInputThemeData(filled: false),
    Tokens.picker: const PickerThemeData(
      labelStyle: .new(fontSize: 12),
      itemStyle: .new(padding: .symmetric(horizontal: 8), fontSize: 16, lineHeight: 1.5),
    ),

    // 导航与容器
    Tokens.tabs: const Style(minWidth: 90, maxWidth: 264, minHeight: 48),
    Tokens.appBar: const AndroidAppBarThemeData(
      style: .new(height: 56, fontSize: 20, fontWeight: .w500),
      centerTitle: false,
      statusBarShadow: true,
      elevation: 4,
    ),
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
    Tokens.dialog: const Style(width: '100%', maxWidth: 560, boxShadow: AndroidShadow.dialog, clipBehavior: .antiAlias),
    Tokens.message: const Style(
      width: '100%',
      maxWidth: 560,
      minHeight: 48,
      fontSize: 14,
      lineHeight: 20 / 14,
      borderRadius: .all(.circular(4)),
      boxShadow: AndroidShadow.popup,
    ),
    Tokens.toast: const Style(
      margin: .only(bottom: 24),
      padding: .symmetric(horizontal: 24, vertical: 15),
      borderRadius: .all(.circular(22)),
      bgColor: .new(0xe6eeeeee),
      color: .new(0xde000000),
      iconColor: .new(0xde000000),
      fontSize: 14,
      lineHeight: 20 / 14,
      maxWidth: 560,
      widthFactor: 1,
      heightFactor: 1,
    ),
  },
  onDark: .new(
    vars: {
      ThemeType.primary: AndroidColors.purple,
      ThemeType.secondary: Color(0xff887eb5),
      ThemeType.success: Color(0xff589477),
      ThemeType.info: Color(0xff6489af),
      ThemeType.warning: Color(0xffb58b51),
      ThemeType.error: Color(0xffb96874),
      Tokens.bgColor: Color(0xff181818),
      Tokens.cardColor: Color(0xff252525),
      Tokens.dividerColor: Color(0x24ffffff),
      Tokens.text: const Style(color: .new(0xfff5f5f5), iconColor: .new(0xfff1f2f3)),

      Tokens.button: const ButtonThemeData(bgColor: .new(0xff414141), borderColor: .new(0xfff5f5f5)),
      Tokens.toast: const Style(bgColor: .new(0xffeeeeee)),
    },
  ),
);
