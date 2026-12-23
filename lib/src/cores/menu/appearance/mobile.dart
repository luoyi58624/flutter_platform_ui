part of '../style.dart';

/// 与浮动工具条的更多菜单共用触屏外观。可用 MenuSlotPolicy.auto 恢复按键提示。
abstract final class _MobileStyle {
  static const preset = MenuStyle(
    style: MobileActionStyle.panel,
    itemStyle: Style(
      minHeight: MobileActionStyle.rowHeight,
      alignment: AlignmentDirectional.centerStart,
      padding: EdgeInsets.symmetric(horizontal: 12),
      onTap: MobileActionStyle.pressed,
      onDisabled: Style(opacity: MobileActionStyle.disabledOpacity),
    ),
    dividerStyle: Style(height: 1),
    leadingStyle: Style(width: 20, alignment: Alignment.center),
    trailingStyle: Style(width: 20, alignment: Alignment.center),
    leadingGap: 8,
    shortcutPolicy: .hidden,
    shortcutGap: 12,
    shortcutStyle: Style(fontSize: 13),
    submenuIcon: Icon.svg(
      '<svg viewBox="0 0 16 16"><path d="M4 6 8 2 12 6 M4 10 8 14 12 10" fill="none" stroke="currentColor" '
      'stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
      size: 14,
    ),
  );
}
