import 'dart:math' show min;

import 'package:android_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/shadow.dart';
import '../menu_item/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 命令菜单。键盘、快捷键、触屏滑选和层级状态复用基础 Menu。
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
