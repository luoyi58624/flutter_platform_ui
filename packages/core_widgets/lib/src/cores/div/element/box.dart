part of 'element.dart';

/// Widget 路径的实际盒子（不是包在 RenderDiv 外的第二层盒子）。
/// 把物理命中、鼠标进出、换树通知送给所属节点。手工 RenderDiv 完全不依赖这些接口。
final class _DivBox extends RenderDiv implements EventHost, EventFocusHost, EventInputHost {
  _DivBox(this._element, ResolvedStyle frame, Semantics? semantics) : super.resolved(frame, semantics: semantics);

  DivElement? _element;

  @override
  bool get managesSlots => true;

  @override
  OnSelectionPaint get selectionPaint => _element?.resolveSelectionPaint() ?? super.selectionPaint;

  /// 只有组件盒有焦点来源。排除语义时不补边界，显式 focused 优先。
  @override
  void describeContainerSemantics(SemanticsConfiguration config) {
    super.describeContainerSemantics(config);
    final focus = _element?._focus?._semanticFocus;
    if (focus == null || semantics?.exclude == true) return;
    if (semantics?.properties.focused == null) config.isFocused = focus.toBoolOrNull();
    config.isSemanticBoundary = true;
  }

  @override
  bool get disabled => _element?.disabled ?? false;

  @override
  EventFocusTarget? get eventFocus => _element?._focus;

  @override
  EventEngin? get eventInput => _element?._input;

  @override
  bool get acceptsFocus => _element?._focus?.acceptsPointer == true && _element!._focus!.node.canRequestFocus;

  @override
  VoidCallback? get cancelFeedback => _element?._timeline?._press?.isNotEmpty == true ? _element!._requestInput : null;

  @override
  Rect? hoverEntryBounds;

  @override
  void focusOnDown(PointerDownEvent input, HitTestEntry entry) {
    final focus = _element?._focus;
    if (!disabled && focus != null && focus.acceptsPointer) {
      // 命中记录已经包含变换后的实际落点，不能再按样式宽高猜测。
      final local = entry is BoxHitTestEntry ? entry.localPosition - contentOrigin : globalToContent(input.position);
      focus.requestFromPointer(input, local);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (DragPointerLock.blocks(this)) {
      result.add(HitTestEntry(dragPointerLockBarrier));
      return true;
    }
    return super.hitTest(result, position: position);
  }

  @override
  void recordHit(BoxHitTestResult result, Offset position) {
    super.recordHit(result, position);
    if (eventInput != null || _element?._focus?.acceptsPointer == true) InputPath.record(result);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      !disabled && super.hitTestChildren(result, position: position);

  @override
  HitTestBehavior? get hitBehavior {
    // 禁用时拦住整个表面，防止后方控件收到穿透的点击。
    if (disabled) return .opaque;
    final input = eventInput;
    if (input != null) return input.event?.behavior ?? .opaque;
    final element = _element;
    if (element != null && (element._tracksHover || element._focus?.acceptsPointer == true)) return .opaque;
    // 纯光标样式也要覆盖无底色的留白，但不能因此拦截后方点击或改变有底色盒的命中。
    final frame = committedResolvedStyle;
    return frame.inheritedBox.cursor != null && frame.box.bgColor == null ? .translucent : null;
  }

  bool get _enter => eventInput?.event?.onPointerEnter != null || _element?._tracksHover == true;
  bool get _exit => eventInput?.event?.onPointerExit != null || _element?._tracksHover == true;

  @override
  PointerEnterEventListener? get onEnter => _enter ? _element?._handlePointerBoundary : null;

  @override
  PointerExitEventListener? get onExit => _exit ? _element?._handlePointerBoundary : null;

  @override
  MouseCursor get cursor => disabled ? resolveCursor(SystemMouseCursors.forbidden) : super.cursor;

  @override
  bool get validForMouseTracker =>
      attached &&
      (_enter ||
          _exit ||
          (disabled || committedResolvedStyle.inheritedBox.cursor != null) && !ScrollCursorFreeze.contains(this));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _element?._input?.attach();
  }

  @override
  void detach() {
    _element?._input?.detach();
    super.detach();
  }

  @override
  void dispose() {
    _element = null;
    super.dispose();
  }
}
