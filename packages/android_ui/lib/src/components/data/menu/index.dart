import 'dart:math' show min;

import 'package:android_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/shadow.dart';
import '../menu_item/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 命令菜单。键盘、快捷键、触屏滑选和层级状态复用基础 Menu。
class const AndroidMenu({
  super.key,
  required final List<MenuItem> items,

  /// 整个菜单的槽位和面板样式，优先于祖先以 [Tokens.menu] 为键提供的 MenuStyle。
  final MenuStyle? style,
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
    HoverIntent hoverIntent = Menu.defaultHoverIntent,
    EdgeInsets viewportPadding = EdgeInsets.zero,
  }) => AndroidMenu(
    items: items,
    style: style,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
    onClose: Popup.of(context).close,
  );

  /// 供选择器、菜单栏和弹出菜单按实例复用，不影响未包装的核心菜单。
  static MenuStyle styleFor(BuildContext context, {MenuStyle? style}) => _Panel.resolve(context, style);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Menu(
      items: items,
      style: _Panel.resolve(context, style, availableWidth: box.maxWidth, items: items),
      itemStyleBuilder: AndroidMenuItem.styleFor,
      itemBuilder: AndroidMenuItem.decorate,
      backIcon: ComponentProvider.of(context).icons.back,
      hoverIntent: hoverIntent,
      onClose: onClose,
      viewportPadding: viewportPadding,
      autofocus: autofocus,
      onUnhandledKey: onUnhandledKey,
    ),
  );
}

abstract final class _Panel {
  /// 独立菜单按实际约束收紧，右键菜单等只借用主题的入口按可用视口收紧。
  static MenuStyle resolve(BuildContext context, MenuStyle? style, {double? availableWidth, List<MenuItem>? items}) {
    final vars = Div.of(context);
    final icons = ComponentProvider.of(context).icons;
    final check = icons.check;
    final config = (vars.getVar<MenuStyle>(Tokens.menu) ?? const MenuStyle()).merge(style);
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
    final custom = local?.bgColor;
    final m3 = context.useM3;
    final defaultPanel = m3 ? vars._m3Panel : vars._m2Panel(local);
    final bg = custom ?? defaultPanel.bgColor!;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final ink =
        local?.color ??
        (custom == null
            ? AndroidContrast.readableInk(AndroidMenuInk.foreground(context), background)
            : AndroidContrast.prefersBlack(background.computeLuminance())
            ? vars.black
            : vars.white);
    final skin = MenuStyle(
      style: defaultPanel.merge(
        Style(
          // 常规宽度是下限。标题、快捷键和箭头并列时按内容扩展，最终仍受视口限制。
          minWidth: local?.width == null ? min(width, m3 ? 112.0 : 196.0) : null,
          direction: Directionality.of(context),
          padding: .symmetric(vertical: 8),
          bgColor: bg,
          color: ink,
          iconColor: ink,
          vars: AndroidMenuInk.panel(context, vars.currentBgColor, background, ink),
          borderRadius: .circular(4),
          clipBehavior: .antiAlias,
          userSelect: .none,
        ),
      ),
      // 空样式表示使用 AndroidMenuItem 的默认行外观，而不是基础平台的默认行。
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
      checkIndicator: check == Icons.check ? AndroidMenuInk.check(compact: compact) : null,
      // 预设图标自行处理 RTL。
      submenuIcon: icons.submenu,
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
}
