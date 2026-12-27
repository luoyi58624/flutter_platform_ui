import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' show DefaultTextStyle, IconTheme;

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

  // 仅保存默认声明。样式不持有 Widget、回调或外部覆盖，随对应的外观预设一同释放。
  static final _primaryStyles = Expando<Style>();
  static final _regularStyles = Expando<Style>();

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final styles = primary ? _primaryStyles : _regularStyles;
    final defaults = styles[skin] ??= _defaults(skin);
    final noMotion = defaults.transition != null && MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Button(
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      disabled: disabled,
      block: block,
      onTap: onTap,
      event: event,
      style: (noMotion ? defaults.copyWith(transition: null) : defaults).merge(style),
      child: child is Widget ? _NativeContent(child: child as Widget) : child,
    );
  }

  /// 尺寸及变体只由外观与主次类型决定，显式覆盖在缓存之外合并。
  Style _defaults(ControlSkin skin) {
    final base = Style(
      minWidth: skin.fluent ? 64 : 92,
      minHeight: skin.controlHeight,
      padding: const .symmetric(horizontal: 12, vertical: 3),
      fontFamily: skin.controlFamily,
      fontSize: skin.controlFontSize,
      lineHeight: 1.25,
      iconSize: 14,
      cursor: SystemMouseCursors.basic,
      userSelect: .none,
      onFocusVisible: skin.focus,
      onDisabled: .new(color: skin.muted, iconColor: skin.muted, cursor: SystemMouseCursors.basic, boxShadow: const []),
    );
    if (skin.contrast) return base.merge(_contrast(skin));
    if (skin.aero) return base.merge(_aero(skin));
    return base.merge(skin.fluent ? _modern(skin) : _flat(skin));
  }

  Style _contrast(ControlSkin s) {
    final highlight = Style(bgColor: s.accent, color: s.onAccent, iconColor: s.onAccent);
    return .new(
      bgColor: primary ? s.accent : s.paper,
      color: primary ? s.onAccent : s.ink,
      iconColor: primary ? s.onAccent : s.ink,
      border: .all(borderColor: s.ink, borderWidth: 2),
      onHover: highlight,
      onTap: .new(bgColor: s.ink, color: s.paper, iconColor: s.paper),
      onDisabled: .new(
        bgColor: s.paper,
        border: .all(borderColor: s.muted, borderWidth: 2),
      ),
    );
  }

  /// 上半段反光、下半段微暗，按压后翻转内缘高光。边框变化不影响内容布局。
  Style _aero(ControlSkin s) {
    LinearGradient gloss(int top, int upper, int lower, int bottom) => .new(
      angle: 180,
      stops: const [0, .49, .51, 1],
      colors: .unmodifiable(<Color>[.new(top), .new(upper), .new(lower), .new(bottom)]),
    );
    final raised = s.dark
        ? gloss(0xff626262, 0xff525252, 0xff474747, 0xff3a3a3a)
        : primary
        ? gloss(0xfffbfdff, 0xfff0f8fd, 0xffdcecf6, 0xffd2eafa)
        : gloss(0xfff8f8f8, 0xffededed, 0xffdddddd, 0xffcfcfcf);
    return .new(
      borderRadius: .circular(3),
      border: .all(borderColor: primary ? s.stroke : s.edge),
      color: s.ink,
      iconColor: s.ink,
      gradient: raised,
      boxShadow: s.relief(),
      onHover: .new(
        border: .all(borderColor: s.stroke),
        gradient: s.dark
            ? gloss(0xff47647a, 0xff3e5a70, 0xff324d64, 0xff2d485e)
            : gloss(0xfff1f9ff, 0xffe0f1fd, 0xffcce8fc, 0xffbce3ff),
      ),
      onTap: .new(
        border: .all(borderColor: .new(s.dark ? 0xff89c6ed : 0xff2c628b)),
        gradient: s.dark
            ? gloss(0xff243744, 0xff304555, 0xff364c5e, 0xff435e74)
            : gloss(0xffc4e5f6, 0xffb1d8ef, 0xff99c8e6, 0xff75b7df),
        boxShadow: s.relief(pressed: true),
      ),
      onDisabled: .new(
        border: .all(borderColor: .new(s.dark ? 0xff565656 : 0xffb8b8b8)),
        gradient: LinearGradient(
          angle: 180,
          colors: s.dark ? const [.new(0xff414141), .new(0xff383838)] : const [.new(0xfff3f3f3), .new(0xffe6e6e6)],
        ),
      ),
    );
  }

  /// 应用样式只在悬停时强调轮廓，按下时改变明度，不改变外框尺寸。
  Style _modern(ControlSkin s) {
    final fill = primary ? s.accent : Color(s.dark ? 0xff555555 : 0xffcccccc);
    final ink = primary ? s.onAccent : s.ink;
    final pressed = Color.lerp(fill, primary ? _awayFrom(ink) : s.ink, .16)!;
    return .new(
      bgColor: fill,
      color: ink,
      iconColor: ink,
      border: .all(borderColor: fill, borderWidth: 2),
      onHover: .new(border: .all(borderColor: s.muted, borderWidth: 2)),
      onTap: .new(
        bgColor: pressed,
        border: const .all(borderColor: .new(0x00000000), borderWidth: 2),
      ),
      onDisabled: .new(
        bgColor: .new(s.dark ? 0xff3c3c3c : 0xffe5e5e5),
        border: const .all(borderColor: .new(0x00000000), borderWidth: 2),
      ),
    );
  }

  // 主按钮按压时向文字相反的明度变化，中等明度的自定义强调色也能保留对比度。
  Color _awayFrom(Color foreground) =>
      foreground == const Color(0xffffffff) ? const .new(0xff000000) : const .new(0xffffffff);

  Style _flat(ControlSkin s) {
    final ink = s.dark ? s.muted : const Color(0xff838383);
    final disabled = s.pushSurface.onDisabled!.copyWith(color: ink, iconColor: ink);
    if (!primary) {
      // 普通按钮收到焦点时是双像素默认框；鼠标落在按钮上时仍以悬停和按下外观为准。
      return s.pushSurface.copyWith(
        transition: ControlSkin.transition,
        onFocus: Style(
          border: .all(borderColor: s.hotEdge, borderWidth: 2),
          onHover: s.pushSurface.onHover,
          onTap: s.pushed,
        ),
        onFocusVisible: Style(
          outline: .new(outlineColor: s.controlInk, outlineStyle: .dotted, outlineWidth: 1, outlineOffset: -4),
        ),
        onDisabled: disabled,
      );
    }
    // 显式 primary 是应用强调色，不与窗口默认按钮混为一谈。
    final target = _awayFrom(s.onAccent);
    return .new(
      options: ControlSkin.nativeEdges,
      bgColor: s.accent,
      color: s.onAccent,
      iconColor: s.onAccent,
      border: .all(borderColor: s.accent),
      transition: ControlSkin.transition,
      onHover: .new(
        bgColor: Color.lerp(s.accent, target, .1),
        border: .all(borderColor: s.stroke),
      ),
      onTap: .new(
        bgColor: Color.lerp(s.accent, target, .2),
        border: .all(borderColor: s.downEdge),
      ),
      onDisabled: disabled,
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
        data: .new(color: style.color),
        child: child,
      ),
    );
  }
}
