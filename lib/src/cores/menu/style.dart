import 'package:el_annotation/el_annotation.dart'
    show $absent, $ElGenUtil, ElFieldGenerator, ElMergeModel, ElModelGenerator;

import '../../official_widgets.dart';

import '../div/index.dart' show BoxShadow, Filter, Style;
import '../icon/index.dart' show Icon;

part 'style.g.dart';

/// 同一层菜单中，前缀、后缀和快捷键列的显示与占位策略。
enum MenuSlotPolicy {
  /// 始终保留该列。
  always,

  /// 仅当本层至少一项有内容时统一保留。
  auto,

  /// 只在有内容的行显示该列。
  none,

  /// 整列隐藏，即使有内容也不构建、不占位。
  hidden,
}

/// 菜单面板及所有子菜单共享的样式。未指定的列策略默认为 [MenuSlotPolicy.auto]。
@ElModelGenerator.copy()
@immutable
class MenuStyle with _$MenuStyle {
  const MenuStyle({
    this.style,
    this.itemStyle,
    this.dividerStyle,
    this.leadingStyle,
    this.trailingStyle,
    this.shortcutStyle,
    this.leadingGap,
    this.shortcutGap,
    this.minShortcutWidth,
    this.leadingPolicy,
    this.trailingPolicy,
    this.shortcutPolicy,
    this.submenuOffset,
    this.submenuIcon,
  }) : assert(leadingGap == null || leadingGap >= 0),
       assert(shortcutGap == null || shortcutGap >= 0),
       assert(minShortcutWidth == null || minShortcutWidth >= 0);

  /// 面板外观及可继承的文字样式。
  /// 声明 [Style.width] 时，菜单行填满扣除内边距后的宽度；仅设置宽度上下限时按内容自适应。
  @ElFieldGenerator(useMerge: true)
  final Style? style;

  /// 行样式。通过 onFocus、onSelected 和 onDisabled 定义各状态外观。
  @ElFieldGenerator(useMerge: true)
  final Style? itemStyle;

  /// 分割线样式。未指定背景色时使用当前作用域的 `Tokens.dividerColor`。
  @ElFieldGenerator(useMerge: true)
  final Style? dividerStyle;

  /// 前缀槽样式。使用固定宽度，省略时取图标大小，默认 16。
  @ElFieldGenerator(useMerge: true)
  final Style? leadingStyle;

  /// 后缀槽样式，宽度规则与 [leadingStyle] 相同。
  @ElFieldGenerator(useMerge: true)
  final Style? trailingStyle;

  /// 快捷键文字样式。留空时直接继承行文字色。设置样式但未指定颜色和透明度时，
  /// 仅将深色文字的 alpha 调整为原值的 54%，浅色文字保持原色。
  @ElFieldGenerator(useMerge: true)
  final Style? shortcutStyle;

  /// 前缀和标题之间的间距。
  final double? leadingGap;

  /// 标题和快捷键之间的最小间距。
  final double? shortcutGap;

  /// 快捷键列最小宽度，包含 [shortcutGap]。
  final double? minShortcutWidth;

  /// 前缀列占位策略。默认 [MenuSlotPolicy.auto]：本层有任一项带前缀时，
  /// 其余项也预留前缀宽度和 [leadingGap]，使标题对齐。
  final MenuSlotPolicy? leadingPolicy;

  /// 后缀列占位策略。默认 [MenuSlotPolicy.auto]：本层有任一项带后缀或子菜单时，
  /// 其余项也为后缀或子菜单箭头预留宽度。
  final MenuSlotPolicy? trailingPolicy;

  /// 快捷键列占位策略。默认 [MenuSlotPolicy.auto]：本层有任一项带快捷键时，
  /// 其余项也预留相同的列宽；设为 [MenuSlotPolicy.none] 可让无快捷键的标题使用这部分空间。
  /// [MenuSlotPolicy.hidden] 只隐藏提示，不影响外接键盘触发命令。
  final MenuSlotPolicy? shortcutPolicy;

  /// 桌面级联子菜单相对父行的偏移，水平负值表示向内覆盖父菜单边缘。
  /// 触屏子菜单从父项原位展开，不使用该偏移。
  final Offset? submenuOffset;

  /// 有子菜单且未设置后缀时使用的图标。
  final Object? submenuIcon;

  static const _chevron =
      '<svg viewBox="0 0 12 12"><path d="M4.5 2 8 6 4.5 10" fill="none" stroke="currentColor" '
      'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  static const _desktopHighlight = Style(
    bgColor: Color(0xff087bf5),
    color: Color(0xffffffff),
    iconColor: Color(0xffffffff),
  );

  /// 桌面菜单的默认外观。面板按内容定宽，示例可单独覆盖宽度和字体。
  static const defaultDesktopStyle = MenuStyle(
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
      onFocus: _desktopHighlight,
      onSelected: _desktopHighlight,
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

  /// 移动端与浮动工具条的更多菜单共用面板和按压反馈。
  /// 默认隐藏按键提示，但仍接受外接键盘；可用 [MenuSlotPolicy.auto] 恢复提示。
  static const defaultMobileStyle = MenuStyle(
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

/// 仅在包内共享。横向工具条与纵向菜单使用相同的字形、背景和触摸反馈。
abstract final class MobileActionStyle {
  static const rowHeight = 42.0;
  static const edge = 4.0;
  static const minWidth = 156.0;
  static const maxWidth = 210.0;
  static const disabledOpacity = .36;
  static const ink = Color(0xff222222);
  static const darkInk = Color(0xffe8eaed);
  static const fontSize = 14.0;
  static const weight = FontWeight.w500;
  static const pressed = Style(
    bgColor: Color.fromRGBO(34, 34, 34, .1),
    onDark: Style(bgColor: Color.fromRGBO(232, 234, 237, .14)),
  );

  static const panel = Style(
    minWidth: minWidth,
    maxWidth: maxWidth,
    padding: EdgeInsets.symmetric(vertical: edge),
    userSelect: .none,
    color: ink,
    iconColor: ink,
    iconSize: 20,
    fontSize: fontSize,
    fontWeight: weight,
    bgColor: Color(0xeafdfdfd),
    onDark: Style(bgColor: Color(0xe82c2c2c), color: darkInk, iconColor: darkInk),
    clipBehavior: .antiAlias,
    borderRadius: BorderRadius.all(Radius.circular(10)),
    backdropFilter: Filter(blur: 13),
    boxShadow: [BoxShadow(color: Color(0x33000000), offset: Offset(0, 6), blurRadius: 20, spreadRadius: -2)],
  );

  /// 横向工具条按按钮总宽排版，不受纵向菜单宽度范围和首尾留白限制。
  static final toolbar = panel.copyWith(minWidth: null, maxWidth: null, padding: null);
}
