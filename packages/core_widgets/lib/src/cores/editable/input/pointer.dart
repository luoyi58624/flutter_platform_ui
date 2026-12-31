part of '../view.dart';

/// 编辑器只接入焦点、键盘显示与内容归属；选择手势全部由公共 Session 处理。
extension _Pointer on EditableState {
  /// 只读时按下即持焦，选择交给文档选区。
  Event get _readOnlyEvents => Event(onTapDown: (_) => _focusNode.requestFocus());

  Event _events() {
    final selection = _selectionSession.events;
    final defaults = _usesDocumentSelection ? _readOnlyEvents : selection;
    // 只接入常用回调，用户可阻止当前阶段的默认动作；识别参数始终由内核管理。
    EventHandler<T> before<T extends EventDetails>(EventHandler<T> callback, EventHandler<T>? action) => (event) {
      callback(event);
      if (!event.defaultPrevented) action?.call(event);
    };
    return defaults.copyWith(
      // 编辑和只读输入共用选区的识别配置，输入层不再另设连击等待规则。
      config: (selection.config ?? const EventConfig()).copyWith(keyRepeatInterval: Duration.zero),
      onTapDown: before(onTapDown, defaults.onTapDown),
      onTap: before(onTap, defaults.onTap),
      onDoubleTap: before(onDoubleTap, defaults.onDoubleTap),
      onLongPress: before(onLongPress, defaults.onLongPress),
      onFocus: onFocus,
      onBlur: onBlur,
      onKeyDown: readOnly ? null : _handleKey,
      onKeyRepeat: readOnly ? null : _handleKey,
      onKeyUp: readOnly ? null : _handleKey,
    );
  }

  SelectionSessionPolicy _selectionPolicy() {
    final desktop = defaultTargetPlatform.isDesktop;
    SelectionAutoScrollConfig curve(SelectionAutoScrollConfig value) =>
        value.withBeltExtents(vertical: verticalAutoScrollBeltExtent, horizontal: horizontalAutoScrollBeltExtent);
    return .new(
      tapCancelDistance: 10,
      longPressDelay: defaultTargetPlatform == TargetPlatform.iOS
          ? const Duration(milliseconds: 500)
          : touchLongPressDelay,
      longPressAutoScrollThreshold: _autoScrollDistance ?? SelectionSessionPolicy.defaultLongPressAutoScrollThreshold,
      clearOnTapOutside: false,
      clearOnEsc: false,
      longPressHaptics: !desktop,
      enableContextMenu:
          _interactive &&
          enabledContextMenu &&
          !_useNativeContextMenu &&
          ComponentProvider.of(context).selectionStyle.contextMenuBuilder != null,
      useNativeContextMenu: _useNativeContextMenu,
      enableInteractiveSelection: _interactive,
      placeCaretOutsideRangeOnMouseDown: desktop,
      touchCaretDrag: !kIsWeb && !desktop,
      precisePointerKinds: const {.mouse, .stylus, .invertedStylus},
      touchAutoScroll: curve(.touch),
      mouseAutoScroll: curve(.documentMouse),
    );
  }

  void _handleSelectionActivation(SelectionActivation activation, SelectionHit? hit, PointerDeviceKind? kind) {
    switch (activation) {
      case SelectionActivation.pointerDown:
        _stopCaretMotion();
        _restartBlink();
        if (kind == PointerDeviceKind.mouse) requestEditorFocus();
      case SelectionActivation.caret:
        _takeSelectionOwnership();
        _requestKeyboard(requireCaret: true);
        _scheduleReveal();
      case SelectionActivation.caretDrag:
      case SelectionActivation.range:
      case SelectionActivation.contextMenu:
        _takeSelectionOwnership();
        requestEditorFocus();
    }
  }

  /// 确认编辑动作后清除所在文档的旧选区；只沿渲染父链找，浮层里的编辑器不会清除锚点所在的页面。
  void _takeSelectionOwnership() {
    final layout = _editableLayout;
    if (layout == null || !mounted) return;
    // 从编辑器自己的最外层渲染节点向上找，只读编辑器内部的文档根不算外层文档。
    for (
      var node = context.findRenderObject()?.parent;
      node != null && node is! SelectionBoundary;
      node = node.parent
    ) {
      if (node is RenderSelectionView) {
        if (selectionGestureCanStartFrom(layout, boundary: node)) node.clearSelection();
        return;
      }
    }
  }

  Object get _tapRegionGroup => tapRegionGroupId ?? _keepFocusGroup ?? this;

  // 外部触摸先等抬起确认点击，滚动不能提前收起键盘。
  void _handleTapOutside(PointerDownEvent event) {
    _outsideTouch = null;
    if (!_focusNode.hasFocus || _selectionSession.contextMenuOpen) return;
    if (event.kind == PointerDeviceKind.touch) {
      _outsideTouch = (event.pointer, event.position);
      return;
    }
    _releaseOutsideFocus();
  }

  void _handleTapUpOutside(PointerUpEvent event) {
    final touch = _outsideTouch;
    _outsideTouch = null;
    if (touch == null || touch.$1 != event.pointer || !_focusNode.hasFocus || _selectionSession.contextMenuOpen) {
      return;
    }
    if ((event.position - touch.$2).distance > kTouchSlop) return;
    _releaseOutsideFocus();
  }

  /// 鼠标按下、触摸抬起时，另一个编辑器可能已请求焦点。先提交它，
  /// 防止旧节点的 unfocus 把待生效的新焦点改回整个焦点域。
  void _releaseOutsideFocus() {
    FocusManager.instance.applyFocusChangesIfNeeded();
    if (mounted && _focusNode.hasFocus) _focusNode.unfocus();
  }
}
