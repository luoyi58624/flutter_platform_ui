import '../cores/div/index.dart' show Div, Semantics;

/// 无预设外观的卡片，正文和内部控件保留各自的语义节点。
class Card extends Div {
  /// 通过 [style] 指定背景、边框和内边距，默认不添加装饰。
  /// [event] 只处理交互，不会将整张卡片声明为读屏按钮。
  Card({super.key, super.style, super.event, super.child}) : super(semantics: _region);

  static final _region = Semantics(container: true, explicitChildNodes: true);
}
