part of '../index.dart';

/// 触发事件由两种定位模式共用，只有指针模式需要记录打开坐标。
extension _PopupTriggers on ElPopupState {
  void _onKeyDown(ElKeyEventDetails event) {
    if (!event.defaultPrevented && event.logicalKey == LogicalKeyboardKey.escape) close();
  }

  /// 一次打开只持有一个显示计时器。松手计时也只接受最初的指针。
  void _cancelAutoClose() {
    _releasePointer = null;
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
    if (_releasePointer != event.pointer) return;
    _releasePointer = null;
    _autoCloseAfter(event is PointerUpEvent ? widget.longPressIntent.showDuration : Duration.zero);
  }

  void _cancelHover() {
    _hover?.dispose();
    _hover = null;
  }

  ElHoverIntentMachine get _intent => _hover ??= ElHoverIntentMachine(
    config: widget.hoverIntent,
    requestOpen: () {
      if (isOpen) return;
      open(position: _pointer?._hoverPoint);
      if (!isOpen) return;
      _openedBy = .hover;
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

  bool _acceptsHover(ElPointerEventDetails event) =>
      widget.hoverIntent.devices?.contains(event.pointerEvent.kind) ?? true;

  void _hoverEnter(ElPointerEventDetails event) {
    if (event.defaultPrevented || !_acceptsHover(event) || event.buttons != 0) return;
    if (_openedBy == .longPress && widget.longPressIntent.keepOpenOnHover) _cancelAutoClose();
    _pointer?._hoverPoint = event.globalPosition;
    _intent.pointerEntered(position: event.globalPosition, open: !isOpen);
  }

  void _hoverMove(ElPointerEventDetails event) {
    if (event.defaultPrevented || !_acceptsHover(event)) return;
    _pointer?._hoverPoint = event.globalPosition;
    _hover?.pointerMoved(event.globalPosition);
  }

  void _hoverExit(ElPointerEventDetails event) {
    if (!_acceptsHover(event)) return;
    // 快速掠过只需取消打开。拖选元素弹窗内容时不因越过边界而关闭。
    if (!isOpen || (_pointer == null && event.buttons != 0)) {
      _cancelHover();
      return;
    }
    _intent.pointerExited();
  }

  void _trigger(ElGestureDetails event, {bool longPress = false}) {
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
    final intent = widget.longPressIntent;
    if (intent.haptics) ElTouchHaptics.activate(event.pointerEvent);
    final duration = intent.showDuration;
    if (duration == null) return;
    if (intent.startTimerOnRelease) {
      _releasePointer = event.pointer;
    } else {
      _autoCloseAfter(duration);
    }
  }

  ElEvent? _triggerEvent() {
    final triggers = widget.triggers;
    final pointer = _pointer;
    final escape = widget.dismissOn.contains(ElPopupDismiss.escape);
    if (pointer == null && triggers.isEmpty && !escape) return null;
    final hover = triggers.contains(ElPopupTrigger.hover);
    final click = triggers.contains(ElPopupTrigger.click);
    final press = triggers.contains(ElPopupTrigger.pointerDown);
    final longPress = triggers.contains(ElPopupTrigger.longPress);
    final intent = widget.longPressIntent;
    final trackRelease = pointer != null || (longPress && intent.startTimerOnRelease && intent.showDuration != null);
    return ElEvent(
      config: longPress
          ? ElEventConfig(
              keyboardActivation: click ? .enter : null,
              longPressDevices: intent.devices,
              longPressDelay: intent.openDelay,
              longPressCancelDistance: intent.cancelDistance,
            )
          : click
          ? const ElEventConfig(keyboardActivation: .enter)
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
      onSecondaryTapDown: triggers.contains(ElPopupTrigger.rightClick) ? _trigger : null,
      onLongPress: longPress ? (event) => _trigger(event, longPress: true) : null,
      onPointerEnter: hover ? _hoverEnter : null,
      onPointerHover: hover && (pointer != null || widget.hoverIntent.moveTolerance != null) ? _hoverMove : null,
      onPointerExit: hover ? _hoverExit : null,
    );
  }

  ElEvent? _panelEvent(MenuPointerDismiss? dismiss) {
    final hover = widget.triggers.contains(ElPopupTrigger.hover) && widget.hoverIntent.enterable;
    final escape = widget.dismissOn.contains(ElPopupDismiss.escape);
    final timed = _openedBy == .longPress && widget.longPressIntent.showDuration != null;
    final keepOnHover = timed && widget.longPressIntent.keepOpenOnHover;
    final keepOnPress = timed && widget.longPressIntent.keepOpenOnPress;
    if (!hover && !keepOnHover && !keepOnPress && !escape && dismiss == null) return null;
    return ElEvent(
      onKeyDown: escape ? _onKeyDown : null,
      // 菜单与子弹窗共享命中记录，滚动仍由面板内的滚动组件处理。
      onPointerDown: dismiss == null && !keepOnPress
          ? null
          : (event) {
              if (keepOnPress) _cancelAutoClose();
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
              if (hover && _acceptsHover(event)) _intent.pointerEntered(open: false);
            }
          : null,
      onPointerExit: hover ? _hoverExit : null,
    );
  }
}
