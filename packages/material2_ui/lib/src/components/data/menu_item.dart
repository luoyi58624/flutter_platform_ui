import 'package:material2_ui/src/core.dart';

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';

/// 菜单普通行、分组标题和分隔线的局部样式。
@immutable
class M2MenuItemThemeData {
  const M2MenuItemThemeData({this.itemStyle, this.groupStyle, this.dividerStyle});

  /// 普通行样式，在 M2 默认状态色之后合并。
  final Style? itemStyle;

  /// 分组标题样式，默认 40 高、14 字号、500 字重。
  final Style? groupStyle;

  /// 分隔线样式，默认 1 高、上下外边距 8。
  final Style? dividerStyle;

  /// 各槽位逐字段合并，不因只覆盖颜色而丢失祖先尺寸。
  M2MenuItemThemeData merge(M2MenuItemThemeData? other) => other == null
      ? this
      : M2MenuItemThemeData(
          itemStyle: itemStyle?.merge(other.itemStyle) ?? other.itemStyle,
          groupStyle: groupStyle?.merge(other.groupStyle) ?? other.groupStyle,
          dividerStyle: dividerStyle?.merge(other.dividerStyle) ?? other.dividerStyle,
        );
}

/// Material 2 菜单项数据，与基础 MenuItem 完全互通；选择与激活逻辑仍由 Menu 负责。
class M2MenuItem extends MenuItem {
  const M2MenuItem({
    super.title,
    super.leading,
    super.trailing,
    super.shortcut,
    super.disabled,
    super.selected,
    super.autofocus,
    super.style,
    super.onPressed,
    super.children,
    super.submenuStyle,
  });

  /// 分组标题不是命令，不参与焦点、滑选和波纹。
  const M2MenuItem.group({required super.title, super.style}) : super.group();

  /// 分隔线不参与交互，其样式仍可逐项覆盖。
  const M2MenuItem.divider({super.style}) : super.divider();

  /// 供 M2Menu 及其他需要相同外观的菜单显式注入。
  /// 菜单共享样式及 MenuItem.style 由基础菜单最后合并。
  static Style styleFor(BuildContext context, MenuItem item) {
    final vars = Div.of(context);
    final local = item.style?.resolveEnvironment(context);
    final theme = M2MenuItemThemeData()
        .merge(vars.getVar<M2MenuItemThemeData>(M2MenuItemThemeData))
        .merge(local?.vars?[M2MenuItemThemeData] as M2MenuItemThemeData?);
    // 子菜单直接继承父 MenuStyle，再合并 submenuStyle，不会重新进入 M2Menu.build。
    // 从当前面板取最终样式，否则独立换底色的子层会沿用父级文字色。
    final menu = context.findAncestorWidgetOfExactType<Menu>()?.style;
    final panel = menu?.style?.resolveEnvironment(context);
    final palette = vars.getVar<_MenuPalette>(M2MenuInk);
    final surface = palette != null && panel?.bgColor != null
        ? Color.alphaBlend(panel!.bgColor!, palette.backdrop)
        : vars.currentBgColor;
    final inherited = vars.currentColor;
    final ink = surface == vars.currentBgColor || panel?.color != inherited
        ? panel?.color ?? inherited
        : M2Contrast.readableInk(inherited, surface);
    if (item.isDivider) {
      return Style(
        height: 1,
        margin: .symmetric(vertical: 8),
        bgColor: ink.withValues(alpha: .12),
      ).merge(theme.dividerStyle);
    }
    if (item.isGroup) {
      return Style(
        minHeight: 40,
        padding: .symmetric(horizontal: 16, vertical: 8),
        fontSize: 14,
        fontWeight: .w500,
        color: M2Contrast.readableInk(ink.withValues(alpha: .60), surface),
      ).merge(theme.groupStyle);
    }
    final fill =
        local?.bgColor ??
        menu?.itemStyle?.resolveEnvironment(context).bgColor ??
        theme.itemStyle?.resolveEnvironment(context).bgColor;
    final colors = !item.selected && fill == null && palette?.surface == surface && palette?.row.color == ink
        ? palette!.row
        : M2MenuInk.row(backdrop: surface, fill: fill, foreground: ink, accent: item.selected ? vars.secondary : null);
    return colors
        .merge(
          Style(
            minHeight: 48,
            padding: .symmetric(horizontal: 16, vertical: 8),
            alignment: AlignmentDirectional.centerStart,
            fontSize: 16,
            lineHeight: 1.5,
            iconSize: 24,
            cursor: item.disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
            userSelect: .none,
          ),
        )
        .merge(theme.itemStyle);
  }

  /// 在原行上附加波纹，不创建第二个激活动作或读屏边界。
  static Widget decorate(BuildContext context, MenuItem item, Div row) => M2MenuInk.ripple(row);
}

typedef _MenuPalette = ({Color backdrop, Color surface, Style row});

/// 菜单栏与命令行共用状态层，不负责命令激活和键盘处理。
abstract final class M2MenuInk {
  static const _pressOpacity = .08;

  /// 长菜单只计算一次普通行的状态色；子层更换底色时从页面底重新合成。
  static Map<Object, Object> panel(Color backdrop, Color surface, Color ink) => {
    Tokens.currentColor: ink,
    Tokens.currentBgColor: surface,
    M2MenuInk: (backdrop: backdrop, surface: surface, row: row(backdrop: surface, foreground: ink)),
  };

  /// 同时考虑键盘焦点和按住键不放时的最大叠色。
  static Style row({
    required Color backdrop,
    required Color foreground,
    Color? fill,
    Color? accent,
    bool adjustForeground = false,
  }) {
    final surface = fill == null ? backdrop : Color.alphaBlend(fill, backdrop);
    final active = accent != null;
    final focusAlpha = active ? .16 : .12;
    final luminance = surface.computeLuminance();
    final light = M2Contrast.prefersBlack(luminance);
    final normal = fill != null || adjustForeground
        ? M2Contrast.readableInk(foreground, surface, luminance: luminance)
        : foreground;
    var tint = active ? M2Contrast.readableInk(accent, surface, luminance: luminance) : normal;
    final peakAlpha = focusAlpha + (1 - focusAlpha) * _pressOpacity;
    final focus = Color.alphaBlend(tint.withValues(alpha: peakAlpha), surface);
    final focusLuminance = focus.computeLuminance();
    // 靠近明暗分界时，状态层不应迫使文字在悬停和焦点之间切换黑白。
    // 此时向远离文字的方向着色；其余情况取对比度最低的底色校正品牌色和图标。
    final reverse = light != M2Contrast.prefersBlack(focusLuminance);
    if (reverse) tint = light ? const Color(0xffffffff) : const Color(0xff000000);
    final useFocus = !reverse && (light ? focusLuminance < luminance : focusLuminance > luminance);
    final worst = useFocus ? focus : surface;
    final limit = useFocus ? focusLuminance : luminance;
    final ink = active || fill != null || adjustForeground
        ? M2Contrast.readableInk(accent ?? foreground, worst, luminance: limit)
        : normal;
    final icon = active ? ink : M2Contrast.readableInk(ink.withValues(alpha: .60), worst, luminance: limit, minimum: 3);
    final disabled = normal.withValues(alpha: .38);
    // 状态样式会替换 bgColor，显式行底必须参与合成，不能在悬停时消失。
    Color layer(double alpha) {
      final color = tint.withValues(alpha: alpha);
      return fill == null ? color : Color.alphaBlend(color, fill);
    }

    return Style(
      color: ink,
      iconColor: icon,
      vars: {Tokens.currentColor: ink, Tokens.currentBgColor: surface, #_menuWave: tint},
      bgColor: active ? layer(.08) : null,
      onSelected: Style(bgColor: layer(active ? .08 : .12)),
      onHover: Style(bgColor: layer(active ? .12 : .04)),
      onFocusVisible: Style(bgColor: layer(focusAlpha)),
      onDisabled: Style(color: disabled, iconColor: disabled, opacity: 1, vars: {Tokens.currentColor: disabled}),
    );
  }

  /// 波纹在状态底和内容之间绘制，避免同时冲淡图标和文字。保留原行的唯一命中与语义。
  static Widget ripple(Div row) {
    final child = row.child;
    return Div(
      key: row.key,
      disabled: row.disabled,
      selected: row.selected,
      autofocus: row.autofocus,
      focusNode: row.focusNode,
      event: row.event,
      semantics: row.semantics,
      style: row.style,
      child: M2RippleFace(
        waveColor: row.style?.vars?[#_menuWave] as Color?,
        child: child is Widget ? child : Div(child: child),
      ),
    ).withRipple(opacity: _pressOpacity);
  }
}
