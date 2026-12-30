part of 'index.dart';

// 选择控件共用最小热区；单个控件的 style 仍可覆盖。
const _choice = Style(
  minWidth: 48,
  minHeight: 48,
  widthFactor: 1,
  heightFactor: 1,
  alignment: .center,
  clipBehavior: .none,
  userSelect: .none,
  cursor: SystemMouseCursors.click,
  onDisabled: .new(cursor: SystemMouseCursors.forbidden),
);

final _m2Style = const Components().style.merge(
  Style(
    vars: {
      Tokens.textColor: Color(0xff242424),
      // 无投影的平面卡片也要能与页面底色区分。
      Tokens.bgColor: Color(0xfff5f5f5),
      Tokens.cardColor: Color(0xffffffff),
      Tokens.button: const ButtonThemeData(
        height: 36,
        blockHeight: 44,
        rounded: 6,
        fontSize: 14,
        bgColor: .new(0xffeeeeee),
        borderWidth: 1,
      ),
      ThemeType.primary: Color(0xff6200ee),
      ThemeType.secondary: Color(0xff6200ee),
      ThemeType.success: AndroidColors.green,
      ThemeType.info: AndroidColors.grey,
      ThemeType.warning: AndroidColors.orange,
      ThemeType.error: Color(0xffb00020),
      Tokens.checkbox: _choice,
      Tokens.radio: _choice,
      Tokens.switchControl: const SwitchThemeData(style: _choice),
      Tokens.dialog: const Style(
        width: '100%',
        maxWidth: 560,
        boxShadow: AndroidShadow.dialog,
        clipBehavior: .antiAlias,
      ),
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
      Tokens.appBar: const AppBarThemeData(centerTitle: false, statusBarShadow: true, elevation: 4),
      Tokens.groupBox: const GroupBoxThemeData(
        titleStyle: .new(
          padding: .fromLTRB(16, 16, 16, 8),
          fontSize: 14,
          lineHeight: 20 / 14,
          fontWeight: .w500,
          letterSpacing: .1,
        ),
      ),
      Tokens.picker: const PickerThemeData(
        labelStyle: .new(fontSize: 12),
        itemStyle: .new(padding: .symmetric(horizontal: 8), fontSize: 16, lineHeight: 1.5),
      ),
      Tokens.slider: SliderThemeData(
        builder: AndroidSliderStyle.build,
        thumbSize: .square(20),
        height: 48,
        trackHeight: 4,
        settleDuration: .new(milliseconds: 120),
        settleCurve: Curves.easeOut,
      ),
    },
    onDark: Style(
      vars: {
        Tokens.textColor: Color(0xfff5f5f5),
        Tokens.bgColor: Color(0xff181818),
        Tokens.cardColor: Color(0xff252525),
        Tokens.button: const ButtonThemeData(bgColor: .new(0xff414141)),
        ThemeType.primary: AndroidColors.purple,
        ThemeType.secondary: Color(0xff887eb5),
        ThemeType.success: Color(0xff589477),
        ThemeType.info: Color(0xff6489af),
        ThemeType.warning: Color(0xffb58b51),
        ThemeType.error: Color(0xffb96874),
        Tokens.toast: const Style(bgColor: .new(0xffeeeeee)),
      },
    ),
  ),
);
