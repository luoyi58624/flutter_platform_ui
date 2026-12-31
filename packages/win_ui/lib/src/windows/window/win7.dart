part of 'index.dart';

/// 浮动 Aero 窗口的标题渐变和红色关闭键。
extension on _Frame {
  core.Style _win7Title(ControlSkin skin, WinWindow window, bool accent, Color paper) => .new(
    bgColor: accent
        ? skin.accent
        : skin.dark
        ? const Color(0xff191919)
        : paper,
    gradient: accent
        ? null
        : core.LinearGradient(
            angle: 180,
            colors: skin.dark
                ? const [Color(0xff506478), Color(0xff2d3a46)]
                : window.active
                ? const [Color(0xffe2f3ff), Color(0xffb4d8f4)]
                : const [Color(0xfff3f6f8), Color(0xffd5e1eb)],
          ),
  );
  double _win7Width(bool close, double width) => close ? width : width * .68;
  core.Style _win7Caption(bool close, Color ink) {
    final normal = _plainCaption(close, ink);
    return close ? normal.copyWith(bgColor: const Color(0xffc34631), color: const Color(0xffffffff)) : normal;
  }
}
