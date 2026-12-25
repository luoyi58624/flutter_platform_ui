import 'package:base_ui/base_ui.dart' as base;
import 'package:core_widgets/core_widgets.dart';

import '../../theme/token.dart';

/// 卡片只在成品层传递正文所在容器的背景色。
class Card extends base.Card {
  Card({super.key, super.event, super.child, Style? style}) : super(style: _resolve(style));

  static Style? _resolve(Style? style) => switch (style) {
    Style(bgColor: final color?) => style.copyWith(vars: {Tokens.currentBgColor: color, ...?style.vars}),
    _ => style,
  };
}
