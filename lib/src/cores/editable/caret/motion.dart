part of '../index.dart';

extension _CaretMotion on ElEditableViewState {
  void _animateStyledCaret(TextSelection selection) {
    if (_caret?.animatePlacement == true) _animateCaret(selection);
  }

  void _animateCaret(TextSelection selection) {
    final previous = _buffer.selection;
    final caret = _caret;
    // 时长为零或光标不绘制时，光标直接落到目标位置。
    if (caret == null ||
        (caret.motionDuration == Duration.zero && caret.motionDelay == Duration.zero) ||
        !caret.visible ||
        caret.color.a <= 0 ||
        selection == previous ||
        !previous.isCollapsed ||
        !selection.isCollapsed ||
        !_focused ||
        !_tickerEnabled ||
        _selectionSession.isSelectionDragActive ||
        _buffer.hasActiveImeComposition) {
      return;
    }
    final layout = _editableLayout;
    if (layout == null) return;
    final from = _animatedCaret.value ?? _caretInViewport(layout, previous);
    final to = _caretInViewport(layout, selection);
    if (from == null || to == null || from == to) return;

    // 重复按键从屏幕当前绘制的位置续接，逻辑光标仍直接移动到目标。
    final animation = _caretAnimation ??= (AnimationController(vsync: this)
      ..addListener(_tickCaretMotion)
      ..addStatusListener(_handleCaretMotionStatus));
    final duration = caret.motionDuration + caret.motionDelay;
    animation.duration = duration;
    final curve = caret.motionDelay == Duration.zero
        ? caret.motionCurve
        : Interval(caret.motionDelay.inMicroseconds / duration.inMicroseconds, 1, curve: caret.motionCurve);
    _caretMotion = (from: from, to: to, selection: selection, curve: curve);
    // 跳动期间由叠层绘制移动中的光标，闪烁暂停。
    _syncCaretVisibility();
    animation.forward(from: 0);
  }

  Rect? _caretInViewport(_RenderEditableLayout layout, TextSelection selection) {
    final caret = _caretIn(selection.extentOffset, selection.affinity);
    if (caret == null) return null;
    final rect = _transformCaret(caret, layout);
    final viewport = layout.viewportRect;
    if (!rect.isFinite || rect.isEmpty || rect.intersect(viewport) != rect) return null;
    return rect.shift(-viewport.topLeft);
  }

  void _tickCaretMotion() {
    final motion = _caretMotion;
    if (motion == null) return;
    _animatedCaret.value = Rect.lerp(motion.from, motion.to, motion.curve.transform(_caretAnimation!.value));
  }

  void _handleCaretMotionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _stopCaretMotion();
  }

  void _stopCaretMotion() {
    if (_caretMotion == null) return;
    _caretMotion = null;
    _caretAnimation?.stop();
    _animatedCaret.value = null;
    _syncCaretVisibility();
  }
}

// 光标叠层：静止、闪烁、渐变与跳动的光标都由它绘制，正文行不再画光标，闪烁只重绘这一层。
//
// 绘制时直接读编辑器的状态；[repaint] 合并了不透明度、光标重绘信号、跳动位置与两个滚动控制器。
class _EditableCaretPainter extends CustomPainter {
  _EditableCaretPainter(this.state, Listenable repaint) : super(repaint: repaint);

  final ElEditableViewState<ElEditableView> state;

  @override
  void paint(Canvas canvas, Size size) => state._paintCaret(canvas, size);

  @override
  bool shouldRepaint(_EditableCaretPainter oldDelegate) => !identical(state, oldDelegate.state);
}
