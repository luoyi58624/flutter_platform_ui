import 'package:flutter/widgets.dart';

import '../../../cores/div/index.dart' show ElBorder, ElBorderSide, ElStyle, ElStyleOptions;
import '../../../cores/menu/index.dart' show ElMenuStyle;
import '../../index.dart' show ElComponentProvider;

const _desktopIcon = ElStyle(options: ElStyleOptions(pixelSnap: true), width: 16, height: 16, iconSize: 16);

/// 桌面命令菜单固定保留前缀、快捷键和后缀三列。
ElMenuStyle desktopMenuStyle(BuildContext context) => ElMenuStyle(
  style: const ElStyle(
    options: ElStyleOptions(pixelSnap: true, physicalPixels: true),
    bgColor: Color(0xffeeeeee),
    border: ElBorder.all(borderWidth: 1, borderColor: Color(0xffa0a0a0)),
    // 缩小阴影再向右下偏移，让左侧和顶部保持清晰。
    boxShadow: [BoxShadow(color: Color(0x80000000), offset: Offset(4, 4), spreadRadius: -2, blurRadius: 1.5)],
    padding: EdgeInsets.symmetric(horizontal: 1, vertical: 3),
    fontSize: 12,
    userSelect: .none,
  ),
  itemStyle: const ElStyle(
    minHeight: 23,
    alignment: AlignmentDirectional.centerStart,
    padding: EdgeInsetsDirectional.only(start: 9, end: 4),
    onFocus: ElStyle(bgColor: Color(0xffffffff)),
    onSelected: ElStyle(bgColor: Color(0xffffffff)),
    onDisabled: ElStyle(color: Color(0xff707070)),
  ),
  dividerStyle: const ElStyle(
    options: ElStyleOptions(pixelSnap: true, physicalPixels: true),
    height: 1,
    margin: EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    border: ElBorder.only(borderTop: ElBorderSide(borderColor: Color(0xff919191))),
  ),
  leadingStyle: _desktopIcon,
  trailingStyle: _desktopIcon,
  leadingPolicy: .always,
  shortcutPolicy: .always,
  trailingPolicy: .always,
  leadingGap: 8,
  shortcutGap: 16,
  minShortcutWidth: 57,
  submenuOffset: const Offset(-3.5, 0),
  submenuIcon: ElComponentProvider.of(context).icons.forward,
);

const _mobileHighlight = ElStyle(bgColor: Color(0x0e18283c), onDark: ElStyle(bgColor: Color(0x18ffffff)));

/// 移动端面板按内容预留图标列，扩大触控区域。
ElMenuStyle mobileMenuStyle(BuildContext context) => ElMenuStyle(
  style: const ElStyle(
    minWidth: 176,
    maxHeight: 456,
    bgColor: Color(0xffffffff),
    margin: EdgeInsets.all(8),
    padding: EdgeInsets.all(6),
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: ElBorder.all(borderWidth: .5, borderColor: Color(0x17000000)),
    boxShadow: [
      BoxShadow(color: Color(0x24132338), offset: Offset(0, 8), blurRadius: 28, spreadRadius: -4),
      BoxShadow(color: Color(0x14132338), offset: Offset(0, 2), blurRadius: 6),
    ],
    fontSize: 15,
    userSelect: .none,
    onDark: ElStyle(
      bgColor: Color(0xff2b2d31),
      border: ElBorder.all(borderWidth: .5, borderColor: Color(0x30ffffff)),
      boxShadow: [BoxShadow(color: Color(0x66000000), offset: Offset(0, 8), blurRadius: 24, spreadRadius: -4)],
    ),
  ),
  itemStyle: const ElStyle(
    minHeight: 48,
    alignment: AlignmentDirectional.centerStart,
    padding: EdgeInsets.symmetric(horizontal: 12),
    borderRadius: BorderRadius.all(Radius.circular(10)),
    onTap: _mobileHighlight,
    onFocus: _mobileHighlight,
    onSelected: _mobileHighlight,
    onDisabled: ElStyle(opacity: 0.45),
  ),
  dividerStyle: const ElStyle(
    height: 1,
    margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    bgColor: Color(0x14132338),
    onDark: ElStyle(bgColor: Color(0x20ffffff)),
  ),
  leadingStyle: const ElStyle(width: 20, height: 20, iconSize: 20, alignment: Alignment.center),
  trailingStyle: const ElStyle(width: 16, iconSize: 16, opacity: .55, alignment: Alignment.centerRight),
  shortcutStyle: const ElStyle(fontSize: 13, opacity: .6),
  leadingGap: 10,
  shortcutGap: 16,
  // 扣除父子面板的外边距，让子菜单与触发行齐平。
  submenuOffset: const Offset(-16, -8),
  submenuIcon: ElComponentProvider.of(context).icons.forward,
);
