part of 'engine.dart';

/// 内联子项的位置、缩放和省略状态，供宿主绘制变换共用。
class DivTextParentData extends ContainerBoxParentData<RenderBox> {
  /// WidgetSpan 按所在文本字号缩放。
  double scale = 1;

  /// 被省略的占位子项不绘制、不命中。
  bool visible = true;

  /// 绘制、命中与命中范围使用同一个可见性条件。
  bool get paintable => visible && scale != 0;
}

/// 将混排内容归一为片段，只为需要独立节点的组件保留占位。
class TextContent {
  TextContent._(this.span, this.spans);
  final InlineSpan span;
  final List<WidgetSpan> spans;

  /// 文档选择首次读取时才建立。按真实片段计数，字体图标也可能占用一个或两个 U+FFFC。
  late final List<int> _placeholderOffsets = _collectPlaceholderOffsets();

  List<int> _collectPlaceholderOffsets() {
    final offsets = <int>[];
    var offset = 0;
    span.visitChildren((run) {
      if (run is WidgetSpan) offsets.add(offset);
      offset += switch (run) {
        TextSpan() => run.text?.length ?? 0,
        PlaceholderSpan() => 1,
        _ => run.toPlainText(includeSemanticsLabels: false).length,
      };
      return offsets.length < spans.length;
    });
    return offsets;
  }

  /// 渲染层不构造组件。混排中的方向图标和组件由 Element 提供相应占位。
  static List<InlineSpan> inlineChildren(Iterable items, {WidgetSpan Function(Object item)? widgetSpan}) => [
    for (final item in items)
      if (item != null) _convert(item, widgetSpan),
  ];

  static InlineSpan _convert(Object? item, [WidgetSpan Function(Object item)? widgetSpan]) => switch (item) {
    InlineSpan span => span,
    InlineSpanProvider provider => provider.toInlineSpan(),
    IconData icon when icon.matchTextDirection =>
      widgetSpan?.call(icon) ?? (throw FlutterError('方向图标需要 WidgetSpan，请交由 Div 挂载。')),
    IconData icon => FontIconSpan(icon),
    Widget widget => widgetSpan?.call(widget) ?? WidgetSpan(child: widget),
    Iterable items => TextSpan(children: inlineChildren(items, widgetSpan: widgetSpan)),
    RenderObject _ => throw FlutterError('不能将 RenderObject 用作文本混排载荷。'),
    _ => TextSpan(text: item?.toString() ?? ''),
  };

  /// 挂载与排版共用占位顺序，只在内容变化时转换。
  factory TextContent.parse(Object? value) {
    if (value is String) {
      assert(++BenchmarkProbe.plainSourceSpanCount > 0);
      return ._(TextSpan(text: value), const []);
    }
    final span = value is IconData ? TextSpan(text: String.fromCharCode(value.codePoint)) : _convert(value);
    List<WidgetSpan>? spans;
    span.visitChildren((child) {
      if (child is WidgetSpan) (spans ??= []).add(child);
      return true;
    });
    return ._(span, spans ?? const []);
  }

  /// 声明保留自缩放标记；排版后的片段提供继承后的字号。两者按占位顺序一一对应。
  /// 沿真实子链测量，不为每次排版和试算复制子列表或收集一份字号表。
  List<PlaceholderDimensions> _measure(
    RenderDiv host,
    flutter.TextPainter painter,
    BoxConstraints available, {
    required bool dry,
  }) {
    final loose = available.loosen();
    final dimensions = <PlaceholderDimensions>[];
    var next = host.firstChild;
    painter.text!.visitChildren((item) {
      if (item is! WidgetSpan) return true;
      final span = spans[dimensions.length];
      final child = next!;
      final data = child.parentData! as DivTextParentData;
      next = data.nextSibling;
      final fontSize = item.style?.fontSize ?? 14;
      final scale = switch (span) {
        SelfScaledWidgetSpan() => 1.0,
        _ when fontSize == 0 => 0.0,
        _ => painter.textScaler.scale(fontSize) / fontSize,
      };
      final limits = scale == 1 || scale == 0 ? loose : loose / scale;
      final size = dry ? child.getDryLayout(limits) : (child..layout(limits, parentUsesSize: true)).size;
      if (!dry) data.scale = scale;
      final baseline = span.alignment == .baseline
          ? (dry ? child.getDryBaseline(limits, span.baseline!) : child.getDistanceToBaseline(span.baseline!)) ??
                size.height
          : null;
      dimensions.add(
        .new(
          size: scale == 1 ? size : size * scale,
          alignment: span.alignment,
          baseline: span.baseline,
          baselineOffset: baseline == null ? null : baseline * scale,
        ),
      );
      return true;
    });
    assert(dimensions.length == spans.length && next == null);
    return dimensions;
  }

  /// 只有真实排版写回位置。超出省略范围的子项仍挂载，但不绘制、不命中。
  void _position(RenderDiv host, List<TextBox> boxes) {
    var index = 0;
    for (var child = host.firstChild; child != null; child = host.childAfter(child)) {
      final data = child.parentData! as DivTextParentData;
      data.visible = index < boxes.length;
      data.offset = data.visible ? .new(boxes[index].left, boxes[index].top) : .zero;
      index++;
    }
  }

  /// 正文和选区完成后按树序画子项。单位缩放无需额外的变换层。
  void _paint(RenderDiv host, PaintingContext context, Offset origin) {
    for (var child = host.firstChild; child != null; child = host.childAfter(child)) {
      final data = child.parentData! as DivTextParentData;
      if (!data.paintable) continue;
      final offset = origin + data.offset;
      if (data.scale == 1) {
        context.paintChild(child, offset);
      } else {
        final box = child;
        context.pushTransform(
          host.needsCompositing,
          offset,
          .diagonal3Values(data.scale, data.scale, 1),
          (inner, off) => inner.paintChild(box, off),
        );
      }
    }
  }

  /// 最后绘制的占位优先命中，坐标变换与绘制相同。
  bool _hitTest(RenderDiv host, BoxHitTestResult result, Offset origin, Offset position) {
    for (var child = host.lastChild; child != null; child = host.childBefore(child)) {
      final data = child.parentData! as DivTextParentData;
      if (!data.paintable) continue;
      final offset = origin + data.offset;
      final box = child;
      bool hit(BoxHitTestResult r, Offset p) => box.hitTest(r, position: p);
      final accepted = data.scale == 1
          ? result.addWithPaintOffset(offset: offset, position: position, hitTest: hit)
          : result.addWithPaintTransform(
              transform: .translationValues(offset.dx, offset.dy, 0)..scaleByDouble(data.scale, data.scale, 1, 1),
              position: position,
              hitTest: hit,
            );
      if (accepted) return true;
    }
    return false;
  }
}
