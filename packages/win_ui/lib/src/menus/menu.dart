import 'package:core_widgets/base_widgets.dart'
    as base
    show ContextMenu, MenuBar, MenuBarItemState, MenuBarState, PopupMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil, Shortcut;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyUpEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show IconTheme, IconThemeData;

import '../components.dart';

part 'menu_bar.dart';
part 'menu_style.dart';
part 'triggers.dart';

/// Windows 命令面板。只提供外观，级联、悬停、快捷键、语义及关闭顺序由核心菜单负责。
///
/// 支持独立展示；用于弹窗时选用 [WinPopupMenu] 或 [WinContextMenu]。
/// 字符串标题以 (A) 或（A）等单个字母或数字收尾时，在当前面板按对应按键打开分支或执行命令。
class const WinMenu({
  super.key,
  required final List<MenuItem> items,

  /// 优先于 Windows 默认样式；各行、各分支仍能局部覆盖。
  final MenuStyle? style,

  /// 首次展示时让面板接管键盘；常驻工具区可关闭此项。
  final bool autofocus = true,
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,
  final EdgeInsets viewportPadding = const EdgeInsets.all(4),

  /// 完成命令或在根面板按 Escape 时请求关闭。
  final VoidCallback? onClose,

  /// 仅转发各级菜单都未处理的按键，例如菜单栏的横向切换。
  final KeyEventResult Function(KeyEvent)? onUnhandledKey,
}) extends StatelessWidget {
  // 需要用户继续输入的 Windows 命令会在助记键之后显示省略号，如“全部提取(A)…”。
  static final _suffix = RegExp(r'[（(]([a-z0-9])[）)](?: *(?:…{1,2}|\.{3}))?$', caseSensitive: false);

  static String? _accessKey(MenuItem item) {
    final title = item.title;
    return title is String ? _suffix.firstMatch(title.trimRight())?.group(1) : null;
  }

  @override
  Widget build(BuildContext context) {
    final skin = _MenuSkin(context, viewportPadding: viewportPadding);
    return Menu(
      items: items,
      style: skin.panel.merge(style),
      itemBuilder: skin.decorateRow,
      itemStyleBuilder: skin.branchStyle,
      desktop: !skin.inline,
      backIcon: _MenuSkin.backIcon,
      autofocus: autofocus,
      hoverIntent: hoverIntent,
      viewportPadding: viewportPadding,
      onClose: onClose,
      accessKey: _accessKey,
      onUnhandledKey: onUnhandledKey,
    );
  }
}
