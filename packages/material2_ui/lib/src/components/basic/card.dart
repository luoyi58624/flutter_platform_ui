import 'package:core_widgets/base_widgets.dart' as base show Card;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/style.dart';

/// 卡片只在成品层传递正文所在容器的背景色。
class Card extends base.Card {
  /// 沿用基础卡片的焦点、选中、禁用和区域语义，仅处理背景色传递。
  Card({
    super.key,
    super.event,
    super.disabled,
    super.selected,
    super.autofocus,
    super.focusNode,
    super.semanticLabel,
    super.child,
    Style? style,
  }) : super(style: _resolve(style));

  static Style? _resolve(Style? style) => switch (style) {
    Style(bgColor: final color?) => style.copyWith(vars: {Tokens.currentBgColor: color, ...?style.vars}),
    _ => style,
  };
}
