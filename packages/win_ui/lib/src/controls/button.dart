import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' show DefaultTextStyle, IconTheme, IconThemeData;

import 'skin.dart';

/// Windows 对话框按钮。与基础 [Button] 共用命中、键盘和读屏行为。
class WinButton extends StatelessWidget {
  const WinButton({
    super.key,
    required this.child,
    this.onTap,
    this.event,
    this.primary = false,
    this.disabled = false,
    this.block = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.style,
  });

  /// 按钮标题、图标或自定义内容。
  final Object child;

  /// 鼠标、空格和回车共用的激活回调；若配置了 [event] 的同名回调则以后者为准。
  final EventHandler<TapEventDetails>? onTap;
  final Event? event;

  /// Win7 使用蓝色强调边，Win10 使用实心强调色。不隐式劫持窗口的回车键。
  final bool primary;
  final bool disabled;
  final bool block;
  final bool autofocus;
  final FocusNode? focusNode;
  final String? semanticLabel;

  /// 最后合并的布局和外观覆盖。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final base = Style(
      minWidth: skin.fluent ? 64 : 92,
      minHeight: skin.fluent ? 32 : 24,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      fontSize: skin.fluent ? 14 : 13,
      lineHeight: 1.25,
      iconSize: 14,
      cursor: skin.fluent ? SystemMouseCursors.basic : SystemMouseCursors.click,
      userSelect: .none,
      onFocusVisible: skin.focus,
      onDisabled: Style(
        color: skin.muted,
        iconColor: skin.muted,
        cursor: SystemMouseCursors.forbidden,
        boxShadow: const [],
      ),
    );
    return Button(
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      disabled: disabled,
      block: block,
      onTap: onTap,
      event: event,
      style: base
          .merge(
            skin.contrast
                ? _contrast(skin)
                : skin.aero
                ? _aero(skin)
                : skin.fluent
                ? _modern(skin)
                : _flat(skin),
          )
          .merge(style),
      child: child is Widget ? _NativeContent(child: child as Widget) : child,
    );
  }

  Style _contrast(ControlSkin s) {
    final highlight = Style(bgColor: s.accent, color: s.onAccent, iconColor: s.onAccent);
    return Style(
      bgColor: primary ? s.accent : s.paper,
      color: primary ? s.onAccent : s.ink,
      iconColor: primary ? s.onAccent : s.ink,
      border: Border.all(borderColor: s.ink, borderWidth: 2),
      onHover: highlight,
      onTap: Style(bgColor: s.ink, color: s.paper, iconColor: s.paper),
      onDisabled: Style(
        bgColor: s.paper,
        border: Border.all(borderColor: s.muted, borderWidth: 2),
      ),
    );
  }

  /// 上半段反光、下半段微暗，按压后翻转内缘高光。边框变化不影响内容布局。
  Style _aero(ControlSkin s) {
    LinearGradient gloss(int top, int upper, int lower, int bottom) => LinearGradient(
      angle: 180,
      stops: const [0, .49, .51, 1],
      colors: [Color(top), Color(upper), Color(lower), Color(bottom)],
    );
    final raised = s.dark
        ? gloss(0xff626262, 0xff525252, 0xff474747, 0xff3a3a3a)
        : primary
        ? gloss(0xfffbfdff, 0xfff0f8fd, 0xffdcecf6, 0xffd2eafa)
        : gloss(0xfff8f8f8, 0xffededed, 0xffdddddd, 0xffcfcfcf);
    return Style(
      borderRadius: BorderRadius.circular(3),
      border: Border.all(borderColor: primary ? s.accent : s.edge),
      color: s.ink,
      iconColor: s.ink,
      gradient: raised,
      boxShadow: s.relief(),
      onHover: Style(
        border: Border.all(borderColor: s.accent),
        gradient: s.dark
            ? gloss(0xff47647a, 0xff3e5a70, 0xff324d64, 0xff2d485e)
            : gloss(0xfff1f9ff, 0xffe0f1fd, 0xffcce8fc, 0xffbce3ff),
      ),
      onTap: Style(
        border: Border.all(borderColor: Color(s.dark ? 0xff89c6ed : 0xff2c628b)),
        gradient: s.dark
            ? gloss(0xff243744, 0xff304555, 0xff364c5e, 0xff435e74)
            : gloss(0xffc4e5f6, 0xffb1d8ef, 0xff99c8e6, 0xff75b7df),
        boxShadow: s.relief(pressed: true),
      ),
      onDisabled: Style(
        border: Border.all(borderColor: Color(s.dark ? 0xff565656 : 0xffb8b8b8)),
        gradient: LinearGradient(
          angle: 180,
          colors: s.dark ? const [Color(0xff414141), Color(0xff383838)] : const [Color(0xfff3f3f3), Color(0xffe6e6e6)],
        ),
      ),
    );
  }

  /// 应用样式只在悬停时强调轮廓，按下时改变明度，不改变外框尺寸。
  Style _modern(ControlSkin s) {
    final fill = primary ? s.accent : Color(s.dark ? 0xff555555 : 0xffcccccc);
    final ink = primary ? s.onAccent : s.ink;
    return Style(
      bgColor: fill,
      color: ink,
      iconColor: ink,
      border: Border.all(borderColor: fill, borderWidth: 2),
      onHover: Style(border: Border.all(borderColor: s.muted, borderWidth: 2)),
      onTap: Style(
        bgColor: Color.lerp(fill, s.ink, .28),
        border: Border.all(borderColor: const Color(0x00000000), borderWidth: 2),
      ),
      onDisabled: Style(
        bgColor: Color(s.dark ? 0xff3c3c3c : 0xffe5e5e5),
        border: const Border.all(borderColor: Color(0x00000000), borderWidth: 2),
      ),
    );
  }

  Style _flat(ControlSkin s) {
    final fill = primary ? s.accent : Color(s.dark ? 0xff333333 : 0xffe1e1e1);
    final foreground = primary ? s.onAccent : s.ink;
    // 向与文字相反的明暗方向变化，避免主按钮悬停时降低对比度。
    final target = foreground == const Color(0xffffffff) ? const Color(0xff000000) : const Color(0xffffffff);
    final hover = primary ? Color.lerp(fill, target, .1) : Color(s.dark ? 0xff3f3f3f : 0xffe5f1fb);
    final down = primary ? Color.lerp(fill, target, .2) : Color(s.dark ? 0xff454545 : 0xffcce4f7);
    return Style(
      bgColor: fill,
      color: foreground,
      iconColor: foreground,
      border: Border.all(borderColor: primary ? s.accent : s.edge),
      transition: ControlSkin.transition,
      onHover: Style(
        bgColor: hover,
        border: Border.all(borderColor: s.accent),
      ),
      onTap: Style(
        bgColor: down,
        border: Border.all(borderColor: Color(s.dark ? 0xff4cc2ff : 0xff005499)),
      ),
      onDisabled: Style(
        bgColor: Color(s.dark ? 0xff2b2b2b : 0xffe6e6e6),
        border: Border.all(borderColor: Color(s.dark ? 0xff484848 : 0xffbcbcbc)),
      ),
    );
  }
}

/// 字符串直接由 Div 排版。组合式内容中的 Flutter Text 和 WinIcon 则需要显式接收
/// 这个按钮解析后的前景色，而不是继承窗口的颜色（尤其是深色强调底上的白色字）。
class const _NativeContent({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final style = Div.of(context).textStyle;
    return DefaultTextStyle.merge(
      style: style,
      child: IconTheme.merge(
        data: IconThemeData(color: style.color),
        child: child,
      ),
    );
  }
}
