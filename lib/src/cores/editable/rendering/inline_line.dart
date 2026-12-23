part of 'line.dart';

typedef _InlineSource = ({String text, TextRange composing});
typedef _InlineBox = ({TextRange range, Rect rect, TextDirection direction, double rowTop});

/// 只在启用行内规则时挂载，未命中的行仍使用原来的叶子节点。
class EditableInlineLine extends StatefulWidget {
  const EditableInlineLine({super.key, required this.scope, required this.index});

  final EditableScope scope;
  final int index;

  @override
  State<EditableInlineLine> createState() => _EditableInlineLineState();
}

class _EditableInlineLineState extends State<EditableInlineLine> {
  late _InlineSource _source;
  late EditableInlineRules _rules;
  late int _revision;
  late TextRange _composing;

  @override
  void initState() {
    super.initState();
    _listen(widget.scope);
  }

  @override
  void didUpdateWidget(covariant EditableInlineLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.scope, widget.scope)) return;
    _unlisten(oldWidget.scope);
    _listen(widget.scope);
  }

  @override
  void dispose() {
    _unlisten(widget.scope);
    super.dispose();
  }

  void _listen(EditableScope scope) {
    scope.addListener(_changed);
    scope.buffer.addListener(_changed);
  }

  void _unlisten(EditableScope scope) {
    scope.removeListener(_changed);
    scope.buffer.removeListener(_changed);
  }

  _InlineSource _readSource() {
    final buffer = widget.scope.buffer;
    if (widget.index >= buffer.lineCount) return (text: '', composing: TextRange.empty);
    final range = buffer.lineRange(widget.index);
    return (
      text: buffer.getText(range.start, range.end),
      composing: EditableLineLayout._local(buffer.composing, range),
    );
  }

  void _changed() {
    final scope = widget.scope;
    final buffer = scope.buffer;
    final rules = scope.config.inlineRules;
    if (_revision == buffer.docRevision && _composing == buffer.composing && identical(rules, _rules)) return;
    _revision = buffer.docRevision;
    _composing = buffer.composing;
    if (_readSource() == _source && identical(rules, _rules)) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    _revision = scope.buffer.docRevision;
    _composing = scope.buffer.composing;
    _source = _readSource();
    _rules = scope.config.inlineRules;
    final matches = editableInlineMatches(_source.text, _source.composing, _rules);
    final ranges = <TextRange>[];
    final spans = <WidgetSpan>[];
    final occurrences = <(Pattern, String), int>{};
    for (final entry in matches) {
      final match = entry.match;
      final marker = (match.pattern, match[0]!);
      final occurrence = occurrences.update(marker, (count) => count + 1, ifAbsent: () => 0);
      final child = entry.builder(context, match);
      if (child == null) continue;
      ranges.add(TextRange(start: match.start, end: match.end));
      spans.add(
        WidgetSpan(
          // 前方普通文字的改变不影响组件身份。相同标记的不同出现各有自己的 State。
          child: KeyedSubtree(key: ValueKey((widget.index, marker, occurrence)), child: child),
          alignment: PlaceholderAlignment.middle,
        ),
      );
    }
    if (spans.isEmpty) return EditableLine(scope: scope, index: widget.index);
    return _InlineLine(
      scope: scope,
      index: widget.index,
      content: _InlineContent(_source, EditableInlineProjection(ranges), spans),
    );
  }
}

class _InlineContent {
  _InlineContent(_InlineSource source, this.projection, this.spans) : text = source.text, composing = source.composing;

  final String text;
  final TextRange composing;
  final EditableInlineProjection projection;
  final List<WidgetSpan> spans;
}

/// 将命中的原文片段压成同一段落里的占位符，保留其余 TextSpan 的样式。
InlineSpan _withInlineChildren(InlineSpan base, _InlineContent inline) {
  final ranges = inline.projection.ranges;
  final children = <InlineSpan>[];
  var offset = 0;
  var index = 0;

  void addText(String text, TextStyle? style) {
    if (text.isEmpty) return;
    final end = offset + text.length;
    var cursor = offset;
    while (index < ranges.length && ranges[index].start < end) {
      final range = ranges[index];
      if (range.start > cursor) {
        children.add(TextSpan(text: text.substring(cursor - offset, range.start - offset), style: style));
      }
      if (range.start >= offset) children.add(inline.spans[index]);
      cursor = range.end;
      if (cursor > end) break;
      index++;
    }
    if (cursor < end) children.add(TextSpan(text: text.substring(cursor - offset), style: style));
    offset = end;
  }

  void visit(InlineSpan span, TextStyle? inherited) {
    final style = inherited?.merge(span.style) ?? span.style;
    if (span is TextSpan) {
      addText(span.text ?? '', style);
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    } else {
      addText(span.toPlainText(includeSemanticsLabels: false), style);
    }
  }

  visit(base, null);
  return TextSpan(style: base.style, children: children);
}

class _InlineLine extends MultiChildRenderObjectWidget {
  _InlineLine({required this.scope, required this.index, required this.content})
    : super(children: [for (final span in content.spans) span.child]);

  final EditableScope scope;
  final int index;
  final _InlineContent content;

  @override
  _RenderInlineLine createRenderObject(BuildContext context) => _RenderInlineLine(scope, index, content);

  @override
  void updateRenderObject(BuildContext context, _RenderInlineLine renderObject) {
    renderObject
      ..scope = scope
      ..index = index
      ..content = content;
  }
}

class _InlineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderInlineLine extends RenderEditableLine
    with
        ContainerRenderObjectMixin<RenderBox, _InlineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _InlineParentData> {
  _RenderInlineLine(super.scope, super.index, this._content);

  _InlineContent _content;

  set content(_InlineContent value) {
    if (identical(value, _content)) return;
    _content = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _InlineParentData) {
      child.parentData = _InlineParentData();
    }
  }

  @override
  void performLayout() {
    // 行内子项服从原有等高行盒。需要更高的内容时由输入样式提高行距。
    final extent = scope.linePitch.roundToDouble();
    final config = scope.config;
    final width = config.softWrap ? constraints.maxWidth : math.min(constraints.maxWidth, scope._inlineViewportWidth);
    final available = math.max(0.0, width - config.caretWidth);
    final childConstraints = BoxConstraints(maxWidth: available, maxHeight: extent);
    final dimensions = <PlaceholderDimensions>[];
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(childConstraints, parentUsesSize: true);
      dimensions.add(PlaceholderDimensions(size: child.size, alignment: PlaceholderAlignment.middle));
    }
    _layoutLine(inlineContent: _content, inlineDimensions: dimensions);
  }

  @override
  void _positionInlineChildren() {
    final layout = lineLayout;
    final projection = layout.inlineProjection;
    if (projection == null) return;
    final painter = layout.painter;
    final placeholders = painter.inlinePlaceholderBoxes!;
    final boxes = <_InlineBox>[];
    final pitch = layout.rowHeight;
    final maxRow = pitch > 0 ? math.max(0, (layout.height / pitch).round() - 1) : 0;
    var row = 0;
    var rowEnd = painter.getLineBoundary(const TextPosition(offset: 0)).end;
    var child = firstChild;
    for (var index = 0; index < placeholders.length && child != null; index++, child = childAfter(child)) {
      final range = projection.ranges[index];
      final placeholder = placeholders[index];
      final start = projection.toLayout(range.start);
      // 强制等高时字形盒可以伸出行盒。先由文字范围确定视觉行，再把真实子项放在行内。
      while (row < maxRow && start >= rowEnd) {
        final nextEnd = painter.getLineBoundary(TextPosition(offset: rowEnd)).end;
        if (nextEnd <= rowEnd) {
          row = (placeholder.toRect().center.dy / pitch).floor().clamp(row, maxRow);
          break;
        }
        row++;
        rowEnd = nextEnd;
      }
      final rowTop = row * pitch;
      final offset = Offset(placeholder.left, rowTop + math.max(0.0, (pitch - child.size.height) / 2));
      final data = child.parentData! as _InlineParentData;
      data.offset = offset;
      boxes.add((range: range, rect: offset & child.size, direction: placeholder.direction, rowTop: rowTop));
    }
    layout._inlineBoxes = boxes;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      lineLayout._inlineBoxes.isNotEmpty && defaultHitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (lineLayout._inlineBoxes.isNotEmpty) super.visitChildrenForSemantics(visitor);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    var child = firstChild;
    for (final box in lineLayout._inlineBoxes) {
      final current = child!;
      context.pushClipRect(needsCompositing, offset, box.rect, (context, offset) {
        // 选区底色已由编辑器在正文下方统一绘制，Widget 保留自身颜色和透明度。
        context.paintChild(current, offset + box.rect.topLeft);
      });
      child = childAfter(current);
    }
  }
}
