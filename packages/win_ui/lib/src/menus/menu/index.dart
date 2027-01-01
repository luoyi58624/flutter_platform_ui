import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/base_widgets.dart'
    as base
    show MenuBar, MenuBarItemState, MenuBarState, PopupMenuState, ContextMenuState;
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

/// 命令标题末尾的 (A) 或（A）为助记键。窗口过窄时改为带返回行的子菜单。
class WinMenuState extends MenuState {
  late _MenuSkin _skin;
  _MenuCues? _cues;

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
    _cues = context.dependOnInheritedWidgetOfExactType<_MenuCues>();
    _skin = _MenuSkin(context, viewportPadding: widget.viewportPadding, shell: _cues?.shell ?? false);
    return super.build(context);
  }

  @override
  MenuStyle buildDefaultStyle() => _skin.panel.merge(super.buildDefaultStyle());

  @override
  Style? buildItemStyle(BuildContext context, MenuItem item, MenuStyle style) => _skin.branchStyle(context, item);

  @override
  Widget decorateItem(MenuItem item, Div row) => _skin.decorateRow(context, item, row);

  @override
  Object? buildItemTitle(MenuItem item) => _cues?.enabled == true ? _cue(item) : item.title;

  @override
  Object get backIcon => widget.backIcon ?? _MenuSkin.backIcon;

  @override
  bool get desktop => widget.desktop ?? (!_skin.inline && (_cues?.shell != true || super.desktop));

  @override
  String? Function(MenuItem) get accessKey => widget.accessKey ?? _accessKey;
}
