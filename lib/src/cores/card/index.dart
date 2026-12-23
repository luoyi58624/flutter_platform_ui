import '../../components/token.dart' show Tokens;
import '../button/index.dart' show Button;
import '../div/index.dart';
import '../div/style/cascade/spec.dart' show StyleSpec;

/// 无预设外观的卡片。正文和内部控件各自保留独立的语义节点。
///
/// [Style.bgColor] 通过 [Tokens.currentBgColor] 提供给后代。未设置底色时继承
/// 外层背景；也可通过 [Style.vars] 显式指定，例如卡面使用了渐变或背景图。
class Card extends Div {
  /// [onTap] 表示整卡是一项操作，支持键盘和读屏激活；仅监听 [Event.onTap]
  /// 不会将卡片声明为按钮。两者同时提供时，使用事件中的回调。
  Card({
    super.key,
    Style? style,
    Event? event,
    EventHandler<TapEventDetails>? onTap,
    String? semanticLabel,
    super.child,
  }) : super(
         style: _surface(style),
         event: onTap == null ? event : Button.wrapEvent(event: event, onTap: onTap),
         semantics: onTap == null
             ? Semantics(container: true, explicitChildNodes: true, label: semanticLabel)
             : Button.wrapSemantics(label: semanticLabel, onTap: event?.onTap ?? onTap, mergeDescendants: false),
       );

  /// 在声明底色的同一层注入变量，让 Div 统一处理断点、明暗和交互状态的优先级。
  static Style? _surface(Style? style) {
    if (style == null || style.vars?.containsKey(Tokens.currentBgColor) == true) return style;
    final color = style.bgColor;
    if (color == null && StyleSpec.variantStatesMaskOf(style) == 0) return style;
    return style.copyWith(
      vars: color == null ? style.vars : {...?style.vars, Tokens.currentBgColor: color},
      xs: _surface(style.xs),
      sm: _surface(style.sm),
      md: _surface(style.md),
      lg: _surface(style.lg),
      xl: _surface(style.xl),
      onHover: _surface(style.onHover),
      onTap: _surface(style.onTap),
      onFocusWithin: _surface(style.onFocusWithin),
      onFocus: _surface(style.onFocus),
      onFocusVisible: _surface(style.onFocusVisible),
      onSelected: _surface(style.onSelected),
      onDark: _surface(style.onDark),
      onDisabled: _surface(style.onDisabled),
    );
  }
}
