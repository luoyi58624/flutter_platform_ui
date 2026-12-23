part of '../style.dart';

/// 桌面级联菜单的默认外观，仅负责预设，不控制菜单如何打开。
abstract final class _DesktopStyle {
  static const _chevron =
      '<svg viewBox="0 0 12 12"><path d="M4.5 2 8 6 4.5 10" fill="none" stroke="currentColor" '
      'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  static const _highlight = Style(bgColor: Color(0xff087bf5), color: Color(0xffffffff), iconColor: Color(0xffffffff));

  static const preset = MenuStyle(
    style: Style(
      padding: EdgeInsets.all(5),
      borderRadius: BorderRadius.all(Radius.circular(8)),
      bgColor: Color.fromRGBO(246, 246, 247, .95),
      color: Color(0xff242429),
      iconColor: Color.fromRGBO(36, 36, 41, .65),
      fontSize: 13,
      backdropFilter: Filter(blur: 20, saturate: 1.2),
      boxShadow: [
        BoxShadow(inset: true, spreadRadius: 1, color: Color.fromRGBO(255, 255, 255, .48)),
        BoxShadow(spreadRadius: .5, color: Color.fromRGBO(0, 0, 0, .14)),
        // CSS 阴影模糊半径 9 / 44 对应 sigma 4.5 / 22，反算 Flutter 的 blurRadius。
        BoxShadow(offset: Offset(0, 3), blurRadius: 6.93, spreadRadius: -2, color: Color.fromRGBO(0, 0, 0, .18)),
        BoxShadow(offset: Offset(0, 18), blurRadius: 37.24, spreadRadius: -10, color: Color.fromRGBO(0, 0, 0, .30)),
      ],
    ),
    itemStyle: Style(
      minHeight: 26,
      alignment: AlignmentDirectional.centerStart,
      padding: EdgeInsets.symmetric(horizontal: 10),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      onFocus: _highlight,
      onSelected: _highlight,
      onTap: Style(bgColor: Color(0xff0870df), color: Color(0xffffffff)),
      onDisabled: Style(minHeight: 0),
    ),
    dividerStyle: Style(height: 1, margin: EdgeInsets.symmetric(vertical: 5, horizontal: 7)),
    shortcutStyle: Style(fontSize: 12, letterSpacing: .4),
    trailingStyle: Style(width: 11),
    submenuOffset: Offset(4, 0),
    submenuIcon: Icon.svg(_chevron, size: 11),
    leadingGap: 10,
    shortcutGap: 10,
    trailingPolicy: .none,
    shortcutPolicy: .none,
  );
}
