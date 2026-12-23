part of '../index.dart';

/// 本地位置包含内容身份与修订号，不能把旧偏移恢复到另一份正文。
final class _EditableSelectionPosition {
  const _EditableSelectionPosition(
    this.buffer,
    this.revision,
    this.position, {
    required this.hadFocus,
    this.globalPosition,
  });

  final EditBuffer buffer;
  final int revision;
  final TextPosition position;
  final Offset? globalPosition;

  /// 保留命中时的焦点状态，避免同次按下中提前提交的焦点把首次落位变成移动动画。
  final bool hadFocus;
}

/// 固定端与粒度是一次交互的值，由公共 Session 持有。
final class _EditableSelectionAnchor {
  const _EditableSelectionAnchor(this.base, this.unit, this.range, this.extendsFromAnchor);

  final _EditableSelectionPosition base;
  final SelectionUnit unit;
  final TextRange? range;
  final bool extendsFromAnchor;
}

final class _EditableHandleAnchor {
  const _EditableHandleAnchor(this.fixed, this.caret);

  final _EditableSelectionPosition fixed;
  final bool caret;
}

/// 将连续文本范围接到公共选择流程；不持有手势、滚动或浮层生命周期。
final class _EditableSelectionBackend implements SelectionBackend {
  _EditableSelectionBackend(this.state);

  final ElEditableViewState state;
  final _endpoints = ValueNotifier<SelectionEndpointsInfo?>(null);
  Matrix4? _globalToChromeTransform;

  Offset globalToChromeLocal(Offset global) =>
      _globalToChromeTransform == null ? global : MatrixUtils.transformPoint(_globalToChromeTransform!, global);

  EditBuffer get _buffer => state._buffer;
  EditableSelectionNavigation get _navigation => state._navigation;

  @override
  bool get attached => state.mounted && state._editableLayout != null;

  @override
  bool get enabled => !state._usesDocumentSelection && !state.disabled;

  @override
  Object get bindingIdentity => _buffer;

  @override
  bool get supportsCaret => true;

  @override
  bool get isCollapsed => _buffer.selection.isCollapsed;

  @override
  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable => _endpoints;

  @override
  Iterable<Listenable> get geometryDependencies {
    final layout = state._editableLayout;
    if (layout == null) return const [];
    // 纵向视口位于编辑布局内部，祖先链无法发现它，需要单独监听正文偏移。
    return [state._vertical, ...selectionScrollDependencies(layout)];
  }

  _EditableSelectionPosition _position(TextPosition position, {Offset? globalPosition}) => _EditableSelectionPosition(
    _buffer,
    _buffer.docRevision,
    position,
    hadFocus: state._focused,
    globalPosition: globalPosition,
  );

  bool _valid(_EditableSelectionPosition position) =>
      identical(position.buffer, _buffer) && position.revision == _buffer.docRevision;

  @override
  bool isAnchorValid(Object anchor) => switch (anchor) {
    _EditableSelectionAnchor() => _valid(anchor.base),
    _EditableHandleAnchor() => _valid(anchor.fixed),
    _ => false,
  };

  @override
  SelectionHit? hitTest(Offset global, {bool secondary = false}) {
    final layout = state._editableLayout;
    final box = state._box;
    if (layout == null || box == null) return null;
    // 按完整外壳命中，padding 留白也允许落位、长按移动光标。
    final bounds = box is ElRenderView ? box.selfHitRect : Offset.zero & box.size;
    if (!bounds.contains(box.globalToLocal(global))) return null;
    if (secondary && layout.documentSelectionContains(layout.globalToLocal(global))) return null;
    return SelectionHit(
      value: _position(state.positionAtGlobal(global), globalPosition: global),
      source: layout,
    );
  }

  @override
  bool isPositionSelected(Offset global) {
    // 失焦后隐藏的旧范围不参与命中，重新点击应直接落光标，避免获焦后先闪现旧高亮。
    if (!state._selectionShown) return false;
    final position = state.positionAtGlobal(global).offset;
    final selection = _buffer.selection;
    return position >= selection.start && position <= selection.end;
  }

  @override
  Object? prepareSelection(SelectionHit hit, SelectionUnit unit, {required bool extendFromAnchor}) {
    final value = hit.value;
    if (value is! _EditableSelectionPosition || !_valid(value)) return null;
    final position = value.position;
    if (unit != SelectionUnit.character && state._selectionSession.activePointerKind == PointerDeviceKind.touch) {
      final line = state._scopeOrNull?.lines[_buffer.lineAtOffset(position.offset)];
      final global = value.globalPosition;
      if (line == null || !line.hasViewportOffset || global == null) return null;
      final layout = line.lineLayout;
      final local = line.globalToLocal(global);
      // 选词/段必须从实际文字起手；空白只投影到插入位置，由 Session 转入光标拖动。
      if (!layout.boxes(0, layout.text.length).any((rect) => layout.alignRow(rect).contains(local))) return null;
    }
    final range = switch (unit) {
      SelectionUnit.character => null,
      SelectionUnit.word => _navigation.wordRange(position),
      SelectionUnit.paragraph => _navigation.logicalLineRange(position, includeNewline: true),
    };
    return _EditableSelectionAnchor(
      extendFromAnchor ? _position(_buffer.selection.base) : value,
      unit,
      range,
      extendFromAnchor,
    );
  }

  @override
  bool applySelection(Object anchor, Offset global, {required bool initial, required bool tap}) {
    if (anchor is! _EditableSelectionAnchor || !_valid(anchor.base)) return false;
    var pointer = global;
    var projected = state.positionAtGlobal(pointer);
    if (!initial &&
        !tap &&
        state._selectionSession.activePointerKind != PointerDeviceKind.touch &&
        !state._selectionSession.shouldProjectSelectionOutsideLine(global)) {
      // 离开真实行带时只保留纵向归属，继续用鼠标横坐标更新原行的活动端。
      final caret = state.rectAtOffset(projected.offset, affinity: projected.affinity, global: true);
      if (caret == null || global.dy < caret.top || global.dy > caret.bottom) {
        final selection = _buffer.selection;
        final previous = state.rectAtOffset(selection.extentOffset, affinity: selection.affinity, global: true);
        if (previous == null) return false;
        pointer = Offset(global.dx, previous.center.dy);
        projected = state.positionAtGlobal(pointer);
      }
    }
    final lastLine = state._scopeOrNull?.lines[_buffer.lineCount - 1];
    // 触摸或滚动投影越过末行时选到全文末尾；普通鼠标空白已投影到原行。
    final belowLastLine =
        !initial &&
        !tap &&
        lastLine != null &&
        lastLine.hasViewportOffset &&
        lastLine.globalToLocal(pointer).dy >= lastLine.size.height;
    final position = belowLastLine ? TextPosition(offset: _buffer.length) : projected;
    final fixed = anchor.base.position;
    final unit = anchor.range;
    final TextSelection selection;
    if (unit == null) {
      selection = TextSelection(
        baseOffset: tap && !anchor.extendsFromAnchor ? position.offset : fixed.offset,
        extentOffset: position.offset,
        affinity: position.affinity,
      );
    } else {
      final range = initial
          ? unit
          : switch (anchor.unit) {
              SelectionUnit.word => _navigation.wordRange(position),
              SelectionUnit.paragraph => _navigation.logicalLineRange(position, includeNewline: true),
              SelectionUnit.character => unit,
            };
      final backwards = position.offset < (anchor.extendsFromAnchor ? fixed.offset : unit.start);
      selection = TextSelection(
        baseOffset: anchor.extendsFromAnchor ? fixed.offset : (backwards ? unit.end : unit.start),
        extentOffset: backwards ? range.start : (anchor.extendsFromAnchor ? range.end : math.max(unit.end, range.end)),
        affinity: anchor.unit == SelectionUnit.paragraph && !backwards
            ? TextAffinity.upstream
            : TextAffinity.downstream,
      );
    }
    final changed = selection != _buffer.selection;
    if (tap && changed && anchor.base.hadFocus) state._animateStyledCaret(selection);
    _buffer.setSelection(selection);
    if (!changed && state._desktopMouseSelecting) {
      return _buffer.syncMouseCaretAffinity(selection);
    }
    return changed;
  }

  @override
  Object? prepareHandle(SelectionHandleSide side) {
    final selection = _buffer.selection;
    return _EditableHandleAnchor(
      _position(TextPosition(offset: side == SelectionHandleSide.start ? selection.end : selection.start)),
      selection.isCollapsed,
    );
  }

  ({bool changed, SelectionHandleSide side}) _moveHandle(
    _EditableHandleAnchor anchor,
    SelectionHandleSide side,
    TextPosition position,
  ) {
    if (!_valid(anchor.fixed)) return (changed: false, side: side);
    final TextSelection selection;
    var nextSide = side;
    if (anchor.caret) {
      selection = TextSelection.collapsed(offset: position.offset, affinity: position.affinity);
    } else {
      final fixed = anchor.fixed.position.offset;
      final extent = position.offset == fixed
          ? _navigation.character(position, side != SelectionHandleSide.start)
          : position;
      nextSide = extent.offset < fixed ? SelectionHandleSide.start : SelectionHandleSide.end;
      selection = TextSelection(baseOffset: fixed, extentOffset: extent.offset, affinity: extent.affinity);
    }
    final changed = selection != _buffer.selection;
    _buffer.setSelection(selection);
    return (changed: changed, side: nextSide);
  }

  @override
  ({bool changed, SelectionHandleSide side}) moveHandle(Object anchor, SelectionHandleSide side, Offset global) =>
      anchor is _EditableHandleAnchor
      ? _moveHandle(anchor, side, state.positionAtGlobal(global))
      : (changed: false, side: side);

  @override
  Object? capturePosition(SelectionHandleSide side) {
    final selection = _buffer.selection;
    return _position(
      TextPosition(
        offset: side == SelectionHandleSide.start ? selection.start : selection.end,
        affinity: selection.isCollapsed
            ? selection.affinity
            : (side == SelectionHandleSide.start
                  ? TextAffinity.downstream
                  : state._scope.rangeEndAffinity(selection.end)),
      ),
    );
  }

  @override
  bool restorePosition(Object anchor, SelectionHandleSide side, Object position) {
    if (anchor is! _EditableHandleAnchor ||
        position is! _EditableSelectionPosition ||
        !_valid(anchor.fixed) ||
        !_valid(position)) {
      return false;
    }
    _moveHandle(anchor, side, position.position);
    return true;
  }

  @override
  List<SelectionScrollTarget> scrollTargets(SelectionHit? origin) => [
    SelectionScrollTarget.controller(
      controller: state._vertical,
      renderBox: () => state._editableLayout,
      viewportRect: (box) => (box as _RenderEditableLayout).viewportRect,
    ),
    if (!state.softWrap)
      SelectionScrollTarget.controller(
        controller: state._horizontal,
        renderBox: () => state._editableLayout,
        viewportRect: (box) => (box as _RenderEditableLayout).viewportRect,
      ),
  ];

  // 精确指针拖选已经隐藏触摸控件。保持之前的滚动监听，松手时再校准附属层。
  bool get _preciseDragWithoutChrome =>
      state._selectionSession.isPointerDragging && !state._selectionSession.mobileChrome;

  @override
  void refreshGeometry() {
    if (_preciseDragWithoutChrome) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    final layout = state._editableLayout;
    if ((phase == SchedulerPhase.idle || phase == SchedulerPhase.postFrameCallbacks) &&
        layout != null &&
        state._scopeOrNull != null &&
        identical(layout._scope.buffer, _buffer) &&
        state._geometryDocRevision == _buffer.docRevision) {
      // 纯范围变化不改变排版，立即让公共层拿到同一批端点与角色。
      publishGeometry();
    }
    // 正文、布局和滚动变化仍在帧尾按最终排版校准。
    state._scheduleGeometry();
  }

  /// 帧尾只发布公共附属层需要的几何，不参与连续色带绘制。
  void publishGeometry() {
    if (_preciseDragWithoutChrome) return;
    final layout = state._editableLayout;
    if (layout == null || !enabled || layout.documentRange != null) {
      _endpoints.value = null;
      return;
    }
    final viewport = selectionVisibleViewport(layout, layout.viewportRect);
    if (viewport == null) {
      _endpoints.value = null;
      return;
    }
    final box = state._box;
    if (box == null) return;
    // 与本次端点同批发布逆矩阵，之后只由公共 follower 跟随 retained transform。
    _globalToChromeTransform = Matrix4.tryInvert(box.getTransformTo(null));
    final selection = _buffer.selection;
    final collapsed = selection.isCollapsed;
    final direction = state._scope.config.direction;
    final width = collapsed ? state._scope.config.caretWidth : 0.0;

    Rect? caret(int offset, TextAffinity affinity) {
      final hit = state._caretIn(offset, affinity, width: width);
      return hit == null ? null : MatrixUtils.transformRect(hit.render.getTransformTo(null), hit.rect);
    }

    final start = caret(selection.start, collapsed ? selection.affinity : TextAffinity.downstream);
    final end = collapsed ? start : caret(selection.end, state._scope.rangeEndAffinity(selection.end));
    SelectionHandleEndpoint endpoint(SelectionHandleSide side, Rect? rect) {
      final position = rect == null
          ? Offset(viewport.left, side == SelectionHandleSide.start ? viewport.top - 1 : viewport.bottom + 1)
          : Offset(collapsed ? rect.center.dx : rect.left, rect.top);
      return (
        handleColor: null,
        side: side,
        globalPosition: position,
        lineHeight: rect?.height ?? 1,
        visible:
            _buffer.length > 0 &&
            !viewport.isEmpty &&
            rect != null &&
            viewport.inflate(1).contains(Offset(position.dx, rect.bottom)),
        textDirection: direction,
      );
    }

    Rect? anchor;
    void include(Rect rect) {
      if (!rect.isFinite) return;
      final visible = rect.intersect(viewport);
      if (!visible.isEmpty) anchor = anchor?.expandToInclude(visible) ?? visible;
    }

    if (start != null) include(Rect.fromLTWH(start.left, start.top, math.max(1.0, start.width), start.height));
    if (end != null) include(Rect.fromLTWH(end.left, end.top, math.max(1.0, end.width), end.height));
    if (!collapsed) {
      // 只遍历已排版行并累加可见锚点，不构造全文或背景矩形列表。
      for (final line in state._scope.lines.values) {
        if (!line.hasViewportOffset) continue;
        final row = line.lineLayout;
        final from = math.max(selection.start, row.start) - row.start;
        final to = math.min(selection.end, row.start + row.text.length) - row.start;
        if (to <= from) continue;
        final transform = line.getTransformTo(null);
        for (final rect in row.boxes(from, to)) {
          include(MatrixUtils.transformRect(transform, rect));
        }
      }
    }
    final startEndpoint = endpoint(SelectionHandleSide.start, start);
    final endEndpoint = endpoint(SelectionHandleSide.end, end);
    final SelectionEndpointsInfo endpoints = (
      start: startEndpoint,
      end: endEndpoint,
      dockViewport: !collapsed && !startEndpoint.visible && !endEndpoint.visible && anchor != null ? viewport : null,
      isCollapsed: collapsed,
      toolbarAnchor: anchor,
      fieldBounds: state._textViewportGlobal,
    );
    // 值变化时监听会同步更新滚动依赖。几何相同的重挂也需要重新绑定祖先。
    if (_endpoints.value == endpoints) {
      state._selectionSession.geometryChanged();
    } else {
      _endpoints.value = endpoints;
    }
  }

  @override
  SelectionMagnifierFocus? magnifierLineGeometry(SelectionHandleSide? side) {
    final selection = _buffer.selection;
    final start = side == SelectionHandleSide.start || (side == null && selection.extentOffset == selection.start);
    final hit = state._caretIn(
      start ? selection.start : selection.end,
      selection.isCollapsed
          ? selection.affinity
          : (start ? TextAffinity.downstream : state._scope.rangeEndAffinity(selection.end)),
    );
    if (hit == null) return null;
    final transform = hit.render.getTransformTo(null);
    final caret = MatrixUtils.transformRect(transform, hit.rect);
    final line = MatrixUtils.transformRect(
      transform,
      Rect.fromLTWH(0, hit.rect.top, hit.render.size.width, hit.rect.height),
    );
    return (
      caretX: caret.center.dx,
      line: SelectionLineGeometry(
        lineTop: line.top,
        lineHeight: line.height,
        lineLeft: line.left,
        lineRight: line.right,
      ),
    );
  }

  @override
  void clearSelection() {
    // 由其他视图接管选区时，只把本地范围折叠到光标，输入法组合继续保留。
    _buffer.setSelection(TextSelection.collapsed(offset: _buffer.selection.extentOffset), keepComposing: true);
  }

  void dispose() => _endpoints.dispose();
}
