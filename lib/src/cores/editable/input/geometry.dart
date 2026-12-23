part of '../index.dart';

extension _InputGeometry on ElEditableViewState {
  /// 原生层只覆盖真实正文视口，并避开与正文相交的实际滚动条轨道。
  Rect _platformInputRect(_RenderEditableLayout viewport) {
    var rect = viewport.viewportRect;
    if (_buffer.singleLine || !scrollbars) return rect;
    for (final axis in Axis.values) {
      if (axis == Axis.horizontal && softWrap) continue;
      final controller = axis == Axis.vertical ? _vertical : _horizontal;
      if (!controller.hasClients || controller.position.maxScrollExtent <= controller.position.minScrollExtent) {
        continue;
      }
      final paint = _scrollbarPaint(axis);
      if (paint == null) continue;
      final (box, painter) = paint;
      _ime._watchScrollbar(painter);
      final direction = painter.textDirection ?? TextDirection.ltr;
      final padding = painter.padding.resolve(direction);
      final orientation =
          painter.scrollbarOrientation ??
          (axis == Axis.horizontal
              ? ScrollbarOrientation.bottom
              : direction == TextDirection.rtl
              ? ScrollbarOrientation.left
              : ScrollbarOrientation.right);
      final extent = painter.thickness + painter.crossAxisMargin;
      final local = switch (orientation) {
        ScrollbarOrientation.right => Rect.fromLTWH(
          box.size.width - padding.right - extent,
          padding.top,
          extent,
          box.size.height - padding.vertical,
        ),
        ScrollbarOrientation.left => Rect.fromLTWH(
          padding.left,
          padding.top,
          extent,
          box.size.height - padding.vertical,
        ),
        ScrollbarOrientation.bottom => Rect.fromLTWH(
          padding.left,
          box.size.height - padding.bottom - extent,
          box.size.width - padding.horizontal,
          extent,
        ),
        ScrollbarOrientation.top => Rect.fromLTWH(
          padding.left,
          padding.top,
          box.size.width - padding.horizontal,
          extent,
        ),
      };
      final track = MatrixUtils.transformRect(box.getTransformTo(viewport), local);
      if (!rect.overlaps(track)) continue;
      rect = switch (orientation) {
        ScrollbarOrientation.right => Rect.fromLTRB(rect.left, rect.top, math.max(rect.left, track.left), rect.bottom),
        ScrollbarOrientation.left => Rect.fromLTRB(
          math.min(rect.right, track.right),
          rect.top,
          rect.right,
          rect.bottom,
        ),
        ScrollbarOrientation.bottom => Rect.fromLTRB(rect.left, rect.top, rect.right, math.max(rect.top, track.top)),
        ScrollbarOrientation.top => Rect.fromLTRB(
          rect.left,
          math.min(rect.bottom, track.bottom),
          rect.right,
          rect.bottom,
        ),
      };
    }
    return rect;
  }

  /// 只遍历滚动条包装，遇到编辑根或另一轴立即停止，不扫描正文及行内组件。
  (RenderBox, ScrollbarPainter)? _scrollbarPaint(Axis axis) {
    final key = axis == Axis.vertical ? _verticalScrollbarKey : _horizontalScrollbarKey;
    final otherKey = axis == Axis.vertical ? _horizontalScrollbarKey : _verticalScrollbarKey;
    final root = key.currentContext?.findRenderObject();
    final editor = _editorKey.currentContext?.findRenderObject();
    final other = otherKey.currentContext?.findRenderObject();
    (RenderBox, ScrollbarPainter)? found;
    void visit(RenderObject node) {
      if (found != null || identical(node, editor) || identical(node, other)) return;
      if (node is RenderCustomPaint && node.hasSize) {
        final painter = node.foregroundPainter;
        if (painter is ScrollbarPainter) {
          found = (node, painter);
          return;
        }
      }
      node.visitChildren(visit);
    }

    if (root != null && root.attached) visit(root);
    return found;
  }
}
