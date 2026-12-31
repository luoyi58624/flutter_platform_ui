import 'package:core_widgets/base_widgets.dart' show ButtonState, ButtonThemeData, Tokens;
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
    final styles = _primary ? _primaryStyles : _regularStyles;
    final defaults = styles[skin] ??= _defaults(skin);
    final noMotion = defaults.transition != null && MediaQuery.maybeDisableAnimationsOf(context) == true;
    var surface = noMotion ? defaults.copyWith(transition: null) : defaults;

    // 缓存只存系统外观。局部主题可以随时覆盖或撤销，不能影响同一外观下的其他按钮。
    final theme = Div.of(context).getVar<ButtonThemeData>(Tokens.button);
    if (!skin.contrast &&
        theme != null &&
        (theme.bgColor != null || theme.borderWidth != null || theme.borderColor != null)) {
      final fill = _primary ? null : theme.bgColor;
      final ink = fill == null ? null : skin.foregroundFor(widget.style?.bgColor ?? fill);
      var border = surface.border;
      if (theme.borderWidth != null || theme.borderColor != null) {
        final width = theme.borderWidth ?? 1.0;
        border = width > 0
            ? .all(borderWidth: width, borderColor: theme.borderColor ?? border?.borderTop.borderColor)
            : null;
      }
      surface = surface.copyWith(
        border: border,
        bgColor: fill ?? surface.bgColor,
        // Aero 的不透明渐变会盖住主题底色；悬停和按下时仍使用系统表面及对应的前景。
        gradient: fill == null ? surface.gradient : null,
        color: ink ?? surface.color,
        iconColor: ink ?? surface.iconColor,
        onHover: ink == null || skin.fluent
            ? surface.onHover
            : surface.onHover?.copyWith(color: surface.color, iconColor: surface.iconColor),
        onTap: ink == null
            ? surface.onTap
            : surface.onTap?.copyWith(color: surface.color, iconColor: surface.iconColor),
      );
    }
    return surface.merge((_primary || skin.contrast) && base.bgColor != null ? base.copyWith(bgColor: null) : base);
  }

  /// WinFluent 可在局部切换控件密度，公共主题覆盖这些系统默认值。
  Style _defaults(ControlSkin skin) {
    final base = Style(
      minWidth: skin.fluent ? 64 : 92,
      minHeight: skin.controlHeight,
      fontSize: skin.controlFontSize,
      lineHeight: 1.25,
      cursor: SystemMouseCursors.basic,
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
