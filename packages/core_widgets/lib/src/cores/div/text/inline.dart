import 'package:flutter/foundation.dart' show internal;

import '../../../../flutter_widgets.dart' show InlineSpan, Widget, WidgetSpan;

/// 由组件决定如何参与混排。仅在展开段落时调用，独立子树仍按普通 Widget 挂载。
@internal
abstract interface class InlineSpanProvider implements Widget {
  /// 可直接返回字形片段；需要保留节点身份、布局或绘制行为时返回 [WidgetSpan]。
  InlineSpan toInlineSpan();
}

/// 子组件已自行处理文字缩放，段落按其实际尺寸占位，不再乘一次缩放系数。
@internal
final class SelfScaledWidgetSpan extends WidgetSpan {
  /// 使用子组件的字母基线与正文对齐。
  const SelfScaledWidgetSpan.baseline(Widget child) : super(child: child, alignment: .baseline, baseline: .alphabetic);

  /// 无文字基线的组件按行中线对齐。
  const SelfScaledWidgetSpan.middle(Widget child) : super(child: child, alignment: .middle);
}
