import '../components/token.dart' show Tokens;
import '../cores/div/index.dart';

/// 无预设外观的卡片，正文和内部控件保留各自的语义节点。
///
/// 只将 [Style.bgColor] 提供给后代作为 [Tokens.currentBgColor]。
/// 未设置底色时沿用祖先的值，显式声明的 [Style.vars] 优先。
class Card extends Div {
  Card({super.key, Style? style, super.event, super.child})
    : super(
        style: switch (style) {
          Style(bgColor: final color?) => style.copyWith(vars: {Tokens.currentBgColor: color, ...?style.vars}),
          _ => style,
        },
        semantics: _region,
      );

  static final _region = Semantics(container: true, explicitChildNodes: true);
}
