import 'package:core_widgets/core_widgets.dart';

/// 无预设外观的卡片，正文和内部控件保留各自的语义节点。
class Card extends Div {
  Card({super.key, super.style, super.event, super.child}) : super(semantics: _region);

  static final _region = Semantics(container: true, explicitChildNodes: true);
}
