import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/base_widgets.dart' as base show MenuBar, MenuBarItemState, MenuBarState, PopupMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil, Shortcut;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyUpEvent, LogicalKeyboardKey;

import '../../app/index.dart';
import '../../components/basic/symbol/index.dart' show WinIcon;

part 'menu_bar.dart';
part 'menu_style.dart';
part 'triggers.dart';

part 'win7.dart';
part 'win10.dart';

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

  /// 沿用原段落排版，只给命中的一个字符加线。不重测标题，不改变语义或快捷键匹配。
  /// 有全局换字器时保留完整的原始字符串，避免分段导致翻译失效。
  static Object? _cue(MenuItem item, {bool heading = false, String? Function(MenuItem)? custom}) {
    final title = item.title;
    if (title is! String || title.isEmpty || TextResolver.instance != null) return title;
    final suffix = _suffix.firstMatch(title.trimRight());
    int index;
    if (custom != null) {
      final key = custom(item);
      if (key == null || !_WinMenuBarState._letter.hasMatch(key)) return title;
      index = suffix != null && suffix.group(1)!.toUpperCase() == key.toUpperCase()
          ? suffix.start + 1
          : title.indexOf(RegExp(key, caseSensitive: false));
      if (index < 0) return title;
    } else if (suffix != null) {
      index = suffix.start + 1;
    } else {
      if (!heading) return title;
      index = title.length - title.trimLeft().length;
      if (index == title.length || !_WinMenuBarState._letter.hasMatch(title[index])) return title;
    }
    return TextSpan(
      text: title.substring(0, index),
      children: [
        TextSpan(
          text: title[index],
          style: Style.toTextStyle(const .new(textDecorationLine: .underline)),
        ),
        if (index + 1 < title.length) TextSpan(text: title.substring(index + 1)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = _MenuSkin(context, viewportPadding: viewportPadding);
    return Menu(
      items: items,
      style: skin.panel.merge(style),
      itemBuilder: skin.decorateRow,
      itemStyleBuilder: skin.branchStyle,
      itemTitleBuilder: _MenuCues.visible(context) ? _cue : null,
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
