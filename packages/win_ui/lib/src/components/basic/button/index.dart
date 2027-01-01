import 'package:core_widgets/base_widgets.dart' show ButtonState, ThemeType, TokenExt, transparent;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';

part 'win7.dart';
part 'win10.dart';

/// 外观依赖随树更新，缓存不持有调用方的样式与回调。
class WinButtonState extends ButtonState {
  bool get _primary => widget.type == .primary;

  // 仅保存默认声明。样式不持有 Widget、回调或外部覆盖，随对应的外观预设一同释放。
  static final _primaryStyles = Expando<Style>();
  static final _regularStyles = Expando<Style>();

  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    // 只有原生普通按钮使用桌面版本的底图；文字、描边不能继承 Aero 渐变。
    if (widget.variant != .base || widget.type != null && !_primary) return base.merge(_variant(skin));
    final styles = _primary ? _primaryStyles : _regularStyles;
    final defaults = styles[skin] ??= _defaults(skin);
    final noMotion = defaults.transition != null && MediaQuery.maybeDisableAnimationsOf(context) == true;
    final surface = noMotion ? defaults.copyWith(transition: null) : defaults;
    if (skin.contrast) return base.merge(surface);
    if (skin.fluent) return base.merge(surface).merge(_modern(skin));

    // 主题只作用于当前按钮，不写入共享的系统外观。主按钮保留系统强调色。
    final width = themeData.borderWidth!;
    final edge = _primary ? (skin.aero ? skin.stroke : skin.accent) : themeData.borderColor;
    final border = width > 0 ? Border.all(borderWidth: width, borderColor: edge) : null;
    if (_primary) return base.merge(surface).copyWith(border: border);

    final style = surface.merge(base).copyWith(border: border);
    final fill = widget.style?.bgColor ?? themeData.bgColor!;
    if (fill.a == 0) return style;
    // 显式纯色底替换 Aero 渐变；悬停和按下仍使用系统表面及对应的前景。
    final ink = skin.foregroundFor(fill);
    return style.copyWith(
      gradient: null,
      color: ink,
      iconColor: ink,
      onHover: style.onHover?.copyWith(color: surface.color, iconColor: surface.iconColor),
      onTap: style.onTap?.copyWith(color: surface.color, iconColor: surface.iconColor),
    );
  }

  /// 显式语义色取自当前上下文，不能按全局系统配色缓存。
  Style _variant(ControlSkin skin) {
    final type = widget.type;
    final filled = widget.variant == .flat || widget.variant == .base;
    final accent = skin.contrast ? skin.accent : Div.of(context).getColor(type ?? ThemeType.primary);
    final fill = filled ? accent : transparent;
    final ink = filled
        ? skin.foregroundFor(widget.style?.bgColor ?? fill)
        : type == null || skin.contrast
        ? skin.ink
        : accent;
    final edge = type == null ? themeData.borderColor : accent;
    return .new(
      lineHeight: 1.25,
      cursor: SystemMouseCursors.basic,
      color: ink,
      iconColor: ink,
      bgColor: fill,
      border: widget.variant == .outline && themeData.borderWidth! > 0
          ? .all(borderWidth: themeData.borderWidth, borderColor: skin.contrast ? skin.ink : edge)
          : null,
      onHover: .new(bgColor: filled ? .lerp(fill, ink, .10) : skin.hotFill),
      onTap: .new(bgColor: filled ? .lerp(fill, ink, .20) : skin.downFill),
      onFocusVisible: skin.focus,
      onDisabled: .new(
        color: skin.disabledInk,
        iconColor: skin.disabledInk,
        bgColor: filled ? skin.editDisabled : null,
      ),
    );
  }

  /// 只缓存随系统外观变化的表面和交互反馈。
  Style _defaults(ControlSkin skin) {
    final base = Style(
      lineHeight: 1.25,
      cursor: SystemMouseCursors.basic,
      onFocusVisible: skin.focus,
      onDisabled: .new(color: skin.muted, iconColor: skin.muted, cursor: SystemMouseCursors.basic, boxShadow: const []),
    );
    if (skin.contrast) return base.merge(_contrast(skin));
    if (skin.fluent) return base;
    return base.merge(skin.aero ? _aero(skin) : _flat(skin));
  }

  Style _contrast(ControlSkin s) {
    final highlight = Style(bgColor: s.accent, color: s.onAccent, iconColor: s.onAccent);
    return .new(
      bgColor: _primary ? s.accent : s.paper,
      color: _primary ? s.onAccent : s.ink,
      iconColor: _primary ? s.onAccent : s.ink,
      border: .all(borderColor: s.ink, borderWidth: 2),
      onHover: highlight,
      onTap: .new(bgColor: s.ink, color: s.paper, iconColor: s.paper),
      onDisabled: .new(
        bgColor: s.paper,
        border: .all(borderColor: s.muted, borderWidth: 2),
      ),
    );
  }
}
