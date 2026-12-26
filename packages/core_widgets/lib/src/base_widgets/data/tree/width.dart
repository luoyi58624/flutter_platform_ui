import 'dart:collection';
import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart';

/// 只测量实际挂载的行，已滚出视口的宽度仍保留，避免横向滚动范围来回跳变。
class TreeWidths extends ChangeNotifier {
  final _widths = <Object, double>{};
  final _counts = SplayTreeMap<double, int>();

  double contentWidth(double viewportWidth) => math.max(viewportWidth, _counts.lastKey() ?? 0);

  void report(Object key, double width) {
    if (_widths[key] == width) return;
    final before = _counts.lastKey();
    _remove(key);
    _widths[key] = width;
    _counts.update(width, (count) => count + 1, ifAbsent: () => 1);
    if (_counts.lastKey() != before) notifyListeners();
  }

  void retain(Set<Object> keys) {
    final before = _counts.lastKey();
    for (final key in _widths.keys.where((key) => !keys.contains(key)).toList()) {
      _remove(key);
    }
    if (_counts.lastKey() != before) notifyListeners();
  }

  void clear() {
    if (_widths.isEmpty) return;
    _widths.clear();
    _counts.clear();
    notifyListeners();
  }

  void _remove(Object key) {
    final old = _widths.remove(key);
    if (old == null) return;
    final count = _counts[old]!;
    if (count == 1) {
      _counts.remove(old);
    } else {
      _counts[old] = count - 1;
    }
  }
}

/// 行内容：起始侧是缩进后的前缀（展开控件与图标），随后是标签，排版结果回报给双轴视口。
///
/// 默认标签按自然宽度排版，横向范围随最宽的行增长。[fit] 时标签限制在行的剩余宽度内，
/// 由标签自身的溢出样式截断，只回报前缀加一小段标签，前缀放不下时才产生横向范围。
class TreeRow extends MultiChildRenderObjectWidget {
  TreeRow({
    super.key,
    required this.widths,
    required this.nodeKey,
    required this.padding,
    required this.fit,
    required this.textDirection,
    required Widget lead,
    required Widget label,
  }) : super(children: [lead, label]);

  final TreeWidths widths;
  final Object nodeKey;

  /// 已叠加层级缩进并按阅读方向解析的内边距。
  final EdgeInsets padding;
  final bool fit;
  final TextDirection textDirection;

  @override
  RenderTreeRow createRenderObject(BuildContext context) =>
      RenderTreeRow(widths: widths, nodeKey: nodeKey, padding: padding, fit: fit, textDirection: textDirection);

  @override
  void updateRenderObject(BuildContext context, RenderTreeRow renderObject) {
    renderObject.configure(widths: widths, nodeKey: nodeKey, padding: padding, fit: fit, textDirection: textDirection);
  }
}

class _TreeRowParentData extends ContainerBoxParentData<RenderBox> {}

typedef _RowLayout = ({Size size, Size lead, Size label, double reported});

/// 前缀按自然宽度排在起始侧，标签紧随其后；两者在行高内垂直居中。
class RenderTreeRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TreeRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TreeRowParentData> {
  RenderTreeRow({
    required this._widths,
    required this._nodeKey,
    required this._padding,
    required this._fit,
    required this._textDirection,
  });

  /// 截断模式下标签至少保留的宽度；前缀过宽时横向滚动仍能露出这一段。
  static const fitLabelReserve = 48.0;

  TreeWidths _widths;
  Object _nodeKey;
  EdgeInsets _padding;
  bool _fit;
  TextDirection _textDirection;

  void configure({
    required TreeWidths widths,
    required Object nodeKey,
    required EdgeInsets padding,
    required bool fit,
    required TextDirection textDirection,
  }) {
    _widths = widths;
    _nodeKey = nodeKey;
    _padding = padding;
    _fit = fit;
    _textDirection = textDirection;
    // 结构投影变化后即使内容相同，也需要向新的宽度缓存登记。
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TreeRowParentData) child.parentData = _TreeRowParentData();
  }

  _RowLayout _compute(BoxConstraints constraints, ChildLayouter layoutChild) {
    final inner = BoxConstraints(maxHeight: math.max(0.0, constraints.maxHeight - _padding.vertical));
    final lead = layoutChild(firstChild!, inner);
    final fixed = _padding.horizontal + lead.width;
    final fit = _fit && constraints.hasBoundedWidth;
    final label = layoutChild(
      lastChild!,
      fit ? inner.copyWith(maxWidth: math.max(constraints.maxWidth - fixed, fitLabelReserve)) : inner,
    );
    final natural = fixed + label.width;
    return (
      size: constraints.constrain(Size(natural, math.max(lead.height, label.height) + _padding.vertical)),
      lead: lead,
      label: label,
      // 截断模式回报的是这一行至少需要的宽度，与当前可用宽度无关，缓存的旧值不会撑大横向范围。
      reported: fit ? fixed + math.min(label.width, fitLabelReserve) : natural,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _compute(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final layout = _compute(constraints, ChildLayoutHelper.layoutChild);
    size = layout.size;
    final inner = size.height - _padding.vertical;
    double top(Size child) => _padding.top + (inner - child.height) / 2;
    final ltr = _textDirection == TextDirection.ltr;
    final leadX = ltr ? _padding.left : size.width - _padding.right - layout.lead.width;
    final labelX = ltr ? leadX + layout.lead.width : leadX - layout.label.width;
    (firstChild!.parentData! as _TreeRowParentData).offset = Offset(leadX, top(layout.lead));
    (lastChild!.parentData! as _TreeRowParentData).offset = Offset(labelX, top(layout.label));
    _widths.report(_nodeKey, layout.reported);
  }

  // 两个子节点横向并排，宽度相加、高度取大；标签不折行，最小宽度与自然宽度相同。
  @override
  double computeMinIntrinsicWidth(double height) => computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _padding.horizontal + firstChild!.getMaxIntrinsicWidth(height) + lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _padding.vertical +
      math.max(firstChild!.getMinIntrinsicHeight(double.infinity), lastChild!.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _padding.vertical +
      math.max(firstChild!.getMaxIntrinsicHeight(double.infinity), lastChild!.getMaxIntrinsicHeight(double.infinity));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
