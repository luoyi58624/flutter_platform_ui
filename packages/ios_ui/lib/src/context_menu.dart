import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';
import 'glass.dart';

/// 上下文菜单命令。叶子项执行 onPressed 后自动关闭，带 children 的项进入子菜单。
class CupertinoContextMenuAction extends MenuItem {
  /// 标题、图标和命令均由基础菜单排版、测量和激活。
  const CupertinoContextMenuAction({
    required Object child,
    super.onPressed,
    super.disabled,
    super.leading,
    super.trailing,
    super.autofocus,
    super.style,
    List<CupertinoContextMenuAction> children = const [],
    this.isDestructiveAction = false,
  }) : super(title: child, children: children);

  /// 不可选择的分组分隔线。
  const CupertinoContextMenuAction.divider() : isDestructiveAction = false, super.divider();

  /// 危险操作采用红色文字和图标。
  final bool isDestructiveAction;
}

/// 长按内容或用鼠标右键打开的浮动菜单，普通轻点仍由子组件处理。
///
/// 复用 [ContextMenu] 的指针定位、越界翻转、触摸滑选和键盘导航。
class CupertinoContextMenu extends ContextMenu {
  /// actions 为空时不打开菜单。可通过 popupKey 主动控制开关。
  const CupertinoContextMenu({
    super.key,
    required super.child,
    required List<CupertinoContextMenuAction> actions,
    super.popupKey,
    super.onOpenChanged,
    super.offset,
    super.viewportPadding = const .all(8),
    super.triggers,
    super.style,
  }) : super(menus: actions, transition: const .connected());

  @override
  Widget buildMenu(BuildContext context, List<MenuItem> items) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final ink = vars.textColor;
    final danger = Color(vars.isDark ? 0xffff453a : 0xffff3b30);
    final surface = Color(vars.isDark ? 0xff28282a : 0xfffafafa);
    final contrast = MediaQuery.highContrastOf(context);
    final pressed = Style(bgColor: ink.withValues(alpha: .12));
    return Menu.popup(
      context,
      items: items,
      viewportPadding: viewportPadding,
      backIcon: _back,
      itemStyleBuilder: (_, item) => item is CupertinoContextMenuAction && item.isDestructiveAction
          ? .new(color: danger, iconColor: danger)
          : null,
      style: MenuStyle(
        style: .new(
          minWidth: 192,
          maxWidth: 288,
          padding: .all(modern ? 5 : 0),
          color: ink,
          iconColor: ink,
          fontSize: 17,
          bgColor: contrast ? surface : surface.withValues(alpha: modern ? .78 : .94),
          clipBehavior: .antiAlias,
          borderRadius: .circular(modern ? 24 : 14),
          backdropFilter: contrast ? null : GlassSurface.fallback,
          boxShadow: modern && !contrast
              ? GlassSurface.reflections
              : const [.new(color: .new(0x28000000), blurRadius: 18, offset: .new(0, 5))],
        ),
        itemStyle: .new(
          minHeight: 44,
          padding: const .symmetric(horizontal: 14, vertical: 9),
          borderRadius: modern ? .circular(18) : null,
          cursor: SystemMouseCursors.click,
          onTap: pressed,
          onHover: pressed,
          onFocus: pressed,
          onDisabled: const .new(opacity: .38, cursor: SystemMouseCursors.basic),
        ),
        dividerStyle: .new(height: 1, bgColor: ink.withValues(alpha: .16)),
        leadingGap: 10,
        trailingGap: 12,
        submenuIcon: _forward,
      ).merge(style),
    );
  }

  static const _forward = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m5 2 6 6-6 6" stroke="currentColor" stroke-width="2" fill="none"/></svg>',
    matchTextDirection: true,
  );
  static const _back = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m11 2-6 6 6 6" stroke="currentColor" stroke-width="2" fill="none"/></svg>',
    matchTextDirection: true,
  );
}
