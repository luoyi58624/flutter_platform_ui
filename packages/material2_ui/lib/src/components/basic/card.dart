import 'package:core_widgets/cores.dart';
import 'package:core_widgets/widgets.dart' as core show Card;

import '../../theme/token.dart';

/// 卡片只在成品层传递正文所在容器的背景色。
class Card extends core.Card {
  /// [focusNode] 交给基础卡片管理焦点，不改变卡片的区域语义。
  Card({super.key, super.event, super.focusNode, super.child, Style? style}) : super(style: _resolve(style));

  static Style? _resolve(Style? style) => switch (style) {
    Style(bgColor: final color?) => style.copyWith(vars: {Tokens.currentBgColor: color, ...?style.vars}),
    _ => style,
  };
}
