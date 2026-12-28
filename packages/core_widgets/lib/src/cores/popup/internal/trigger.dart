part of '../popup.dart';

/// 触发事件由两种定位模式共用，只有指针模式需要记录打开坐标。
extension _PopupTriggers on PopupState {
  /// 点击菜单、手动开闭和指针菜单仍由各自的焦点域处理 Escape。
  void _syncEscape() {
    final enabled =
        _pointer == null && widget.dismissOn.contains(PopupDismiss.escape) && widget.triggers.contains(_openedBy);
    setPreviewEscape(enabled ? close : null);
  }

  void _onKeyDown(KeyEventDetails event) {
    if (event.defaultPrevented || !Shortcut.escape.matches(event.originalEvent)) return;
    // 已打开时同时截断外层 Div 冒泡和 Flutter 的 DismissIntent，避免一次关闭两层。
    // 尚在等待悬停时仍取消计时，但不认领按键。
    if (isOpen) {
      event.stopPropagation();
      event.preventDefault();
    }
    close();
  }

  /// 一次打开只持有一个显示计时器。松手计时也只接受最初的指针。
  void _cancelAutoClose() {
    _releasePointer = null;
    _stopReading?.call();
    _stopReading = null;
    _showTimer?.cancel();
    _showTimer = null;
  }

  void _autoCloseAfter(Duration? duration) {
    if (duration == null) return;
    if (duration <= Duration.zero) {
      close();
    } else {
      _showTimer = Timer(duration, close);
    }
  }

  void _onRelease(PointerEvent event) {
    if (_pointer?._down?.pointer == event.pointer) _pointer?._down = null;
    if (_hoverDragPointer == event.pointer) {
      _hoverDragPointer = null;
      if (isOpen) _intent.pointerExited(viewId: event.viewId);
    }
    if (_releasePointer != event.pointer) return;
    _releasePointer = null;
    _autoCloseAfter(event is PointerUpEvent ? widget.longPressIntent.showDuration : Duration.zero);
  }

  void _cancelHover() {
    _hoverDragPointer = null;
    _hover?.dispose();
    _hover = null;
  }

  HoverIntentMachine get _intent => _hover ??= HoverIntentMachine(
    config: widget.hoverIntent,
    requestOpen: () {
      if (isOpen) return;
      open(position: _pointer?._hoverPoint);
      if (!isOpen) return;
      _openedBy = .hover;
      _syncEscape();
      _autoCloseAfter(widget.hoverIntent.showDuration);
    },
    requestClose: close,
    // 悬停路由使用全局坐标，不能直接使用根 Overlay 内的布局矩形。
    rectsOf: () => [if (_pointer == null) ?_globalRect(context), ?_globalRect(_active?.key.currentContext)],
  );

  Rect? _globalRect(BuildContext? context) {
    final box = context?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
  }

  bool _acceptsHover(PointerEventDetails event) =>
      widget.hoverIntent.devices?.contains(event.pointerEvent.kind) ?? true;

  void _hoverEnter(PointerEventDetails event) {
    if (event.defaultPrevented || !_acceptsHover(event)) return;
    _hoverDragPointer = null;
    if (event.buttons != 0) return;
    if (_openedBy == .longPress && widget.longPressIntent.keepOpenOnHover) _cancelAutoClose();
    _pointer?._hoverPoint = event.globalPosition;
    _intent.pointerEntered(position: event.globalPosition, open: !isOpen);
  }

  void _hoverMove(PointerEventDetails event) {
    if (event.defaultPrevented || !_acceptsHover(event)) return;
    _pointer?._hoverPoint = event.globalPosition;
    _hover?.pointerMoved(event.globalPosition);
  }

  void _hoverExit(PointerEventDetails event) {
    if (!_acceptsHover(event)) return;
    if (!isOpen) {
      _cancelHover();
      return;
    }
    // 拖选内容时越界不关闭，只有在外面松开同一指针才开始离开倒计时。
    if (_pointer == null && event.buttons != 0) {
      _hoverDragPointer = event.pointer;
      return;
    }
    _intent.pointerExited(viewId: event.pointerEvent.viewId);
  }

  void _trigger(GestureDetails event, {bool longPress = false}) {
    if (event.defaultPrevented) return;
    if (_pointer == null && _outsidePointer != null && _outsidePointer == event.pointer) {
      _outsidePointer = null;
      event.stopPropagation();
      return;
    }
    if (_pointer != null) event.preserveFocus();
    final previous = isOpen ? _active : null;
    open(position: _pointer == null ? null : event.globalPosition);
    if (longPress && !isOpen) {
      // 打开被拒绝时不认领长按，保留子控件的点击资格。
      event.preventDefault();
      return;
    }
    event.stopPropagation();
    if (!longPress || !isOpen || previous == _active) return;
    _openedBy = .longPress;
    _syncEscape();
    final intent = widget.longPressIntent;
    if (intent.haptics) TouchHaptics.activate(event.pointerEvent);
    final duration = intent.showDuration;
    if (duration == null) return;
    if (intent.startTimerOnRelease) {
      _releasePointer = event.pointer;
    } else {
      _autoCloseAfter(duration);
    }
  }

  Event? _triggerEvent() {
    final triggers = widget.triggers;
    final pointer = _pointer;
    final escape = widget.dismissOn.contains(PopupDismiss.escape);
    if (pointer == null && triggers.isEmpty && !escape) return null;
    final hover = triggers.contains(PopupTrigger.hover);
    final click = triggers.contains(PopupTrigger.click);
    final press = triggers.contains(PopupTrigger.pointerDown);
    final longPress = triggers.contains(PopupTrigger.longPress);
    final intent = widget.longPressIntent;
    final trackRelease =
        pointer != null ||
        (hover && widget.hoverIntent.closeOnExit) ||
        (longPress && intent.startTimerOnRelease && intent.showDuration != null);
    return Event(
      config: longPress
          ? EventConfig(
              keyboardActivation: click ? .enter : null,
              longPressDevices: intent.devices,
              longPressDelay: intent.openDelay,
              longPressCancelDistance: intent.cancelDistance,
            )
          : click
          ? const EventConfig(keyboardActivation: .enter)
          : null,
      onKeyDown: escape ? _onKeyDown : null,
      onPointerDown: pointer != null || press || hover
          ? (event) {
              if (event.pointerEvent case final PointerDownEvent down) pointer?._down = down;
              if (!isOpen) _cancelHover();
              if (_openedBy == .hover && widget.hoverIntent.closeOnPress && !event.defaultPrevented) close();
              if (press && event.buttons == kPrimaryButton) _trigger(event);
            }
          : null,
      onPointerUp: trackRelease ? (event) => _onRelease(event.pointerEvent) : null,
      onPointerCancel: trackRelease ? _onRelease : null,
      onTap: click ? _trigger : null,
      onSecondaryTapDown: triggers.contains(PopupTrigger.rightClick) ? _trigger : null,
      onLongPress: longPress ? (event) => _trigger(event, longPress: true) : null,
      onPointerEnter: hover ? _hoverEnter : null,
      onPointerHover: hover && (pointer != null || widget.hoverIntent.moveTolerance != null) ? _hoverMove : null,
      onPointerExit: hover ? _hoverExit : null,
    );
  }

  Event? _panelEvent(_PointerDismiss? dismiss, bool atHeightLimit) {
    final hover = widget.triggers.contains(PopupTrigger.hover) && widget.hoverIntent.enterable;
    final escape = widget.dismissOn.contains(PopupDismiss.escape);
    final timed = _openedBy == .longPress && widget.longPressIntent.showDuration != null;
    final keepOnHover = timed && widget.longPressIntent.keepOpenOnHover;
    final keepOnPress = timed && widget.longPressIntent.keepOpenOnPress;
    final pauseOnPress = timed && atHeightLimit && !keepOnPress;
    final trackRelease = hover && _pointer == null && widget.hoverIntent.closeOnExit;
    if (!hover && !keepOnHover && !keepOnPress && !pauseOnPress && !escape && dismiss == null) return null;
    return Event(
      onKeyDown: escape ? _onKeyDown : null,
      onPointerUp: trackRelease ? (event) => _onRelease(event.pointerEvent) : null,
      onPointerCancel: trackRelease ? _onRelease : null,
      // 指针弹窗与所有子层共享命中记录，滚动仍由面板内的滚动组件处理。
      onPointerDown: dismiss == null && !keepOnPress && !pauseOnPress
          ? null
          : (event) {
              if (keepOnPress) _cancelAutoClose();
              if (pauseOnPress) _pauseReading(event.pointerEvent);
              dismiss?.markInside(event.pointerEvent);
            },
      onPointerSignal: dismiss == null
          ? null
          : (event) {
              if (event.pointerEvent case final PointerScrollEvent scroll) dismiss.markInside(scroll);
            },
      onPointerPanZoomStart: dismiss == null ? null : (event) => dismiss.markInside(event.pointerEvent),
      onPointerEnter: hover || keepOnHover
          ? (event) {
              // 面板在按住期间恰好出现在指针下方，不算主动悬停。
              if (keepOnHover && event.buttons == 0) _cancelAutoClose();
              if (hover && _acceptsHover(event)) {
                _hoverDragPointer = null;
                _intent.pointerEntered(open: false);
              }
            }
          : null,
      onPointerExit: hover ? _hoverExit : null,
    );
  }
}
