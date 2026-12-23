part of '../view.dart';

/// 已解析的光标样式，字段全部填满；记录按值比较，值相等的声明不会触发重绘。
typedef _ResolvedCaret = ({
  bool visible,
  Color color,
  double width,
  double? height,
  double radius,
  Offset offset,
  bool showInSelection,
  ResolvedBlink blink,
  bool animatePlacement,
  Duration motionDuration,
  Curve motionCurve,
  Duration motionDelay,
});

/// 把编辑状态和样式转换为光标叠层的可见性、闪烁与绘制指令。
extension _CaretOverlay on ElEditableViewState {
  // Duration 在常量构造函数里无法断言，取值时再校验：亮灭时长必须为正，其余负值按 0 处理。
  static Duration _phase(Duration? value, Duration fallback, String name) {
    if (value == null) return fallback;
    assert(value > Duration.zero, 'ElCaretBlink.$name 必须大于 0');
    return value > Duration.zero ? value : const Duration(milliseconds: 1);
  }

  static Duration _nonNegative(Duration? value, Duration fallback) {
    final result = value ?? fallback;
    return result < Duration.zero ? Duration.zero : result;
  }

  /// 合并宿主样式，再用正文颜色和编辑根的过渡补全光标配置。
  _ResolvedCaret _resolveCaret(TextStyle text) {
    final style = defaultCaretStyle.merge(caretStyle);
    final fallbackColor = text.color ?? text.foreground?.color ?? ElEditableViewState._defaultCaretColor;
    final transition = _editorTransition(ElTransitionField.transform);
    const defaults = CaretBlinkController.defaults;
    final blink = style.blink;
    return (
      visible: style.visible ?? true,
      color: style.color ?? fallbackColor,
      width: style.width ?? 1.5,
      height: style.height,
      radius: style.radius ?? 0,
      offset: style.offset ?? Offset.zero,
      showInSelection: style.showInSelection ?? true,
      blink: (
        enabled: blink?.enabled ?? defaults.enabled,
        on: _phase(blink?.onDuration, defaults.on, 'onDuration'),
        off: _phase(blink?.offDuration, defaults.off, 'offDuration'),
        resume: _nonNegative(blink?.resumeDelay, defaults.resume),
        fade: _nonNegative(blink?.fadeDuration, defaults.fade),
        fadeCurve: blink?.fadeCurve ?? defaults.fadeCurve,
      ),
      animatePlacement: transition != null,
      motionDuration: _nonNegative(style.motionDuration, transition?.duration ?? const Duration(milliseconds: 80)),
      motionCurve: style.motionCurve ?? transition?.curve ?? Curves.ease,
      motionDelay: style.motionDuration == null ? _nonNegative(transition?.delay, Duration.zero) : Duration.zero,
    );
  }

  // 任何输入、移动光标或按下指针后光标先保持常亮 resumeDelay，再按亮灭时长闪烁。
  void _restartBlink() {
    _caretBlink.restart(run: _blinkShouldRun);
    _caretRepaint.notify();
  }

  // 拖光标水滴与鼠标拖选时光标常亮；浮层被关闭后计时照常推进，自动恢复闪烁。
  bool get _caretHeld =>
      (_selectionSession.isHandleDragInProgress && _buffer.selection.isCollapsed) || _desktopMouseSelecting;

  bool get _desktopMouseSelecting =>
      _desktopPointerBehavior &&
      _selectionSession.isPointerDragging &&
      _selectionSession.activePointerKind == PointerDeviceKind.mouse;

  bool get _desktopPointerBehavior => _selectionSession.policy.placeCaretOutsideRangeOnMouseDown;

  // 手势结束后保留活动端，触摸选区继续使用原有的句柄与工具条。
  bool get _desktopRangeCaret =>
      _desktopMouseSelecting ||
      (_desktopPointerBehavior && !_selectionSession.mobileChrome && _selectionSession.activePointerKind == null);

  /// 静止的光标此刻是否可以绘制：已持焦且可编辑、样式可见且不透明、没有选区或允许在选区中显示。
  ///
  /// 触摸选区（句柄与工具条）不经过 [_desktopRangeCaret]，因此一律不显示。
  bool get _caretPaintable {
    final caret = _caret;
    if (caret == null || readOnly || !_focused || !caret.visible || caret.color.a <= 0) return false;
    return _buffer.selection.isCollapsed || (caret.showInSelection && _desktopRangeCaret);
  }

  /// 是否需要闪烁计时：光标可绘制、没有跳动动画、闪烁开启，且 ticker 与应用都处于活动状态。
  bool get _blinkShouldRun =>
      _caretPaintable && _caretMotion == null && _caret!.blink.enabled && _tickerEnabled && _appResumed;

  // 条件变化时按需开始或停止计时，已在计时则保持相位；同时请叠层重绘。
  void _syncCaretVisibility() {
    if (_disposed) return;
    _caretBlink.update(run: _blinkShouldRun);
    _caretRepaint.notify();
  }

  void _configureBlink(_ResolvedCaret caret) {
    if (!_caretBlink.configure(caret.blink)) return;
    if (_caretBlink.active) _restartBlink();
  }

  /// 换上新解析的光标样式；值相等时什么都不做，不重绘、不重新计时。
  void _applyCaret(_ResolvedCaret caret) {
    if (caret == _caret) return;
    _caret = caret;
    _configureBlink(caret);
    _syncCaretVisibility();
  }

  /// 叠层绘制光标：静止、闪烁、渐变与跳动都在这里。
  ///
  /// 位置在绘制时按行的变换现算，滚动与重排的当帧即可跟上；越出视口的部分被裁掉。
  /// height、offset、radius 只作用于这里，几何查询仍用逻辑矩形。
  void _paintCaret(Canvas canvas, Size size) {
    final caret = _caret;
    final layout = _editableLayout;
    if (caret == null || layout == null) return;
    final motion = _caretMotion;
    Rect? logical;
    if (motion != null) {
      logical = _animatedCaret.value ?? motion.from;
    } else if (_caretPaintable) {
      final selection = _buffer.selection;
      final hit = _caretIn(selection.extentOffset, selection.affinity);
      if (hit != null) logical = _transformCaret(hit, layout).shift(-layout.viewportRect.topLeft);
    }
    if (logical == null || !logical.isFinite) return;
    final opacity = motion != null || _desktopMouseSelecting ? 1.0 : _caretBlink.opacity.value;
    final alpha = caret.color.a * opacity.clamp(0.0, 1.0);
    if (alpha <= 0) return;
    var rect = logical;
    final height = caret.height;
    if (height != null && height < rect.height) {
      rect = Rect.fromLTWH(rect.left, rect.center.dy - height / 2, rect.width, height);
    }
    rect = rect.shift(caret.offset);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(caret.radius)),
        Paint()..color = caret.color.withValues(alpha: alpha),
      )
      ..restore();
  }
}

/// 光标叠层的重绘信号；行在卸载途中仍可能报告变化，释放后的通知直接忽略。
class _CaretRepaint extends ChangeNotifier {
  bool _disposed = false;

  void notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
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
