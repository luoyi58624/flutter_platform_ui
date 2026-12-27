import 'dart:math' show min;

import 'package:material2_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/contrast.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';
import '../basic/icon.dart';
import 'menu_item.dart';

/// 菜单面板的颜色、圆角与海拔，未配置字段沿用祖先。
@immutable
class M2MenuThemeData {
  const M2MenuThemeData({this.bgColor, this.color, this.rounded, this.elevation})
    : assert(rounded == null || rounded >= 0 && rounded < double.infinity),
      assert(elevation == null || elevation >= 0 && elevation < double.infinity);

  /// 默认卡片色，深色主题下随海拔抬亮。显式指定的颜色不再叠加，支持半透明背景。
  final Color? bgColor;

  /// 默认跟随主题正文；显式换底时按合成背景选择黑色或白色。
  final Color? color;

  /// 默认 4。
  final double? rounded;

  /// 默认 8，0 明确清除投影。
  final double? elevation;

  /// 只覆盖非空字段。
  M2MenuThemeData merge(M2MenuThemeData? other) => other == null
      ? this
      : M2MenuThemeData(
          bgColor: other.bgColor ?? bgColor,
          color: other.color ?? color,
          rounded: other.rounded ?? rounded,
          elevation: other.elevation ?? elevation,
        );
}

/// Material 2 命令菜单。键盘、快捷键、触屏滑选和层级状态复用基础 Menu。
class const M2Menu({
  super.key,
  required final List<MenuItem> items,

  /// 整个菜单的槽位和面板样式，优先于祖先以 M2Menu 为键提供的 MenuStyle。
  final MenuStyle? style,
  final M2MenuThemeData? themeData,
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,

  /// 命令执行后请求关闭；为空时可常驻页面。
  final VoidCallback? onClose,
  final EdgeInsets viewportPadding = EdgeInsets.zero,
  final bool autofocus = true,

  /// 菜单栏等宿主处理逻辑菜单未消费的按键，不覆盖已有命令或子菜单导航。
  final KeyEventResult Function(KeyEvent event)? onUnhandledKey,
}) extends StatelessWidget {
  /// 在 Popup.builder 内构造，叶子命令执行后关闭所在弹层。
  static Widget popup(
    BuildContext context, {
    required List<MenuItem> items,
    MenuStyle? style,
    M2MenuThemeData? themeData,
    HoverIntent hoverIntent = Menu.defaultHoverIntent,
    EdgeInsets viewportPadding = EdgeInsets.zero,
  }) => M2Menu(
    items: items,
    style: style,
    themeData: themeData,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
    onClose: Popup.of(context).close,
  );

  /// 供选择器、菜单栏和弹出菜单按实例复用，不影响未包装的核心菜单。
  static MenuStyle styleFor(BuildContext context, {MenuStyle? style, M2MenuThemeData? themeData}) =>
      _resolve(context, style, themeData);

  /// 独立菜单按实际约束收紧，右键菜单等只借用主题的入口按可用视口收紧。
  static MenuStyle _resolve(
    BuildContext context,
    MenuStyle? style,
    M2MenuThemeData? themeData, {
    double? availableWidth,
    List<MenuItem>? items,
  }) {
    final vars = Div.of(context);
    final icons = M2PlatformIcons.resolve(context);
    final check = icons?.check;
    final config = (vars.getVar<MenuStyle>(M2Menu) ?? const MenuStyle()).merge(style);
    final local = config.style?.resolveEnvironment(context);
    final limit = availableWidth ?? MediaQuery.maybeSizeOf(context)?.width ?? double.infinity;
    final width = min(
      limit,
      min(Style.resolveLength(local?.width, limit) ?? limit, Style.resolveLength(local?.maxWidth, limit) ?? limit),
    );
    // 常规行两边留 32，前缀占 40，勾选列占 60。先收起快捷键提示（按键仍可用），
    // 再把方框周围的空白让给正文。紧凑行只需 32 + 32 + 32，仍放不下才隐藏前缀。
    final em = MediaQuery.textScalerOf(context).scale(16);
    final compact = width < 132 + 2.5 * em;
    final narrow = width < 96 + 3 * em;
    final theme = const M2MenuThemeData(rounded: 4, elevation: 8)
        .merge(vars.getVar<M2MenuThemeData>(M2MenuThemeData))
        .merge(local?.vars?[M2MenuThemeData] as M2MenuThemeData?)
        .merge(themeData);
    final custom = local?.bgColor ?? theme.bgColor;
    final bg = custom ?? M2MenuInk.elevatedSurface(vars, elevation: theme.elevation!) ?? vars.cardColor;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final ink =
        local?.color ??
        theme.color ??
        (custom == null
            ? M2Contrast.readableInk(M2MenuInk.foreground(vars), background)
            : M2Contrast.prefersBlack(background.computeLuminance())
            ? vars.black
            : vars.white);
    final skin = MenuStyle(
      style: .new(
        // 常规宽度是下限。标题、快捷键和箭头并列时按内容扩展，最终仍受视口限制。
        minWidth: local?.width == null ? min(width, 196.0) : null,
        direction: Directionality.of(context),
        padding: .symmetric(vertical: 8),
        bgColor: bg,
        color: ink,
        iconColor: ink,
        fontFamily: 'Roboto',
        fontFamilyFallback: M2MenuInk.fallback(vars),
        fontWeight: .w500,
        vars: M2MenuInk.panel(vars.currentBgColor, background, ink),
        boxShadow: M2Shadow.elevation(theme.elevation!),
        borderRadius: .circular(theme.rounded!),
        clipBehavior: .antiAlias,
        userSelect: .none,
      ),
      // 空样式表示使用 M2MenuItem 的默认行外观，而不是基础平台的默认行。
      itemStyle: narrow ? const .new(padding: .all(8)) : const .new(),
      // 固定槽宽而非缩小点击区。20 的字形在 24 槽内居中，标题从起边 56 开始。
      leadingStyle: const .new(width: 24, iconSize: 20, alignment: .center, heightFactor: 1),
      trailingStyle: const .new(width: 24, iconSize: 20, fontSize: 12, alignment: .center, heightFactor: 1),
      // 行内提示色由状态层提供。禁用时不再给 .38 的文字叠透明度。
      shortcutStyle: const .new(fontSize: 12, fontWeight: .w400, lineHeight: 16 / 12, letterSpacing: .35),
      leadingGap: compact ? 8 : 16,
      trailingGap: compact ? 8 : 12,
      shortcutGap: 16,
      // 前缀统一对齐；快捷键和子菜单只在有内容的行占位，避免大字号时两列同时挤掉标题。
      leadingPolicy: narrow ? .hidden : .auto,
      shortcutPolicy: width < 72 + 6 * em ? .hidden : .none,
      trailingPolicy: .none,
      // 保留自定义预设的前缀勾选；默认样式只在行尾画一份状态标记。
      selectedIcon: check == Icons.check ? null : check,
      checkIndicator: check == Icons.check ? M2MenuInk.check(compact: compact) : null,
      // 预设图标自行处理 RTL。显式关闭图标时不要落回核心的文本箭头。
      submenuIcon: icons?.submenu ?? const SizedBox.shrink(),
    ).merge(config);
    // 仅当某一条快捷键与勾选列共用一行时，才额外为该列留出 60。
    if (config.shortcutPolicy == null &&
        skin.shortcutPolicy != .hidden &&
        width < 132 + 6 * em &&
        items != null &&
        items.any((item) => item.shortcut != null && item.showsCheck(skin))) {
      return skin.merge(const .new(shortcutPolicy: .hidden));
    }
    return skin;
  }

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(
    context,
    (_) => LayoutBuilder(
      builder: (context, box) => Menu(
        items: items,
        style: _resolve(context, style, themeData, availableWidth: box.maxWidth, items: items),
        itemStyleBuilder: M2MenuItem.styleFor,
        itemBuilder: M2MenuItem.decorate,
        backIcon: M2PlatformIcons.resolve(context)?.back,
        hoverIntent: hoverIntent,
        onClose: onClose,
        viewportPadding: viewportPadding,
        autofocus: autofocus,
        onUnhandledKey: onUnhandledKey,
      ),
    ),
  );
}
