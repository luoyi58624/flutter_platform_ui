part of 'slider.dart';

/// 只在指针会话内保留命中的端点和连续拖动值，数值的交换、吸附和提交由 SliderState 处理。
extension _SliderInteraction on SliderState {
  Event _events(bool single) {
    void dragStart(GestureDetails event) {
      _start(event, dragging: true);
      // 越过阈值的这一帧只有 start，没有 update。绝对模式要立即追到指针位置；
      // 相对模式仍以手势胜出的这一点为原点，不累加识别前的位移。
      if (!widget.relativeDrag) _seek(event);
    }

    return Event(
      onPointerDown: _down,
      onPointerCancel: _cancel,
      onPointerEnter: _hover,
      onPointerHover: _hover,
      onPointerExit: (_) {
        if (_hoverAxis == null) return;
        _hoverAxis = null;
        _refresh();
      },
      onPointerUp: (event) {
        if (event.pointer != _pointer) return;
        // tap 在原始抬起后裁决。
        _pointerDown = false;
        if (_dragging) return;
        if (_active) {
          _finish(event);
        } else {
          // tap 仍可使用指针编号，但原始指针已抬起，无须继续监听第二触点。
          _stopWatchingPointers();
        }
      },
      onTap: (event) {
        _start(event);
        if (!_downOnThumb) _seek(event);
        _finish(event);
      },
      onHorizontalDragStart: _vertical ? null : dragStart,
      onHorizontalDragUpdate: _vertical ? null : _move,
      onHorizontalDragEnd: _vertical ? null : _finish,
      onHorizontalDragCancel: _vertical ? null : _cancel,
      onVerticalDragStart: _vertical ? dragStart : null,
      onVerticalDragUpdate: _vertical ? _move : null,
      onVerticalDragEnd: _vertical ? _finish : null,
      onVerticalDragCancel: _vertical ? _cancel : null,
      onKeyDown: single ? _key : null,
      onFocus: single ? (_) => _refresh() : null,
      onBlur: single ? (_) => _cancelInteraction() : null,
    );
  }

  void _cancelInteraction() {
    _discardPointer();
    _refresh();
  }

  void _reset() {
    _pointer = null;
    _pointerDown = false;
    _active = false;
    _dragging = false;
    _touchDrag = false;
    _rawValues = null;
    _stopWatchingPointers();
  }

  void _stopWatchingPointers() {
    _stopObserving?.call();
    _stopObserving = null;
  }

  void _observePointer(PointerEvent event) {
    if (event is PointerDownEvent && event.kind == PointerDeviceKind.touch && event.pointer != _pointer) {
      _cancelInteraction();
    }
  }

  RenderBox get _box => _control.currentContext!.findRenderObject() as RenderBox;

  int _nearest(double physical) {
    if (!widget.isRange) return 0;
    final a = _physical(_position(_displayValues[0])), b = _physical(_position(_displayValues[1]));
    final da = (physical - a).abs(), db = (physical - b).abs();
    if (da != db) return da < db ? 0 : 1;
    return (_reversed ? physical > a : physical < a) ? 0 : 1;
  }

  void _hover(GestureDetails event) {
    int? hovered() => isThumbHovered(0)
        ? 0
        : widget.isRange && isThumbHovered(1)
        ? 1
        : null;
    final previous = hovered();
    _hoverAxis = _axisPoint(_box.globalToLocal(event.globalPosition));
    if (previous != hovered()) _refresh();
  }

  void _down(PointerEventDetails event) {
    if (disabled || changing || _pointerDown || event.buttons != kPrimaryButton) return;
    final down = event.pointerEvent;
    _pointer = down.pointer;
    _pointerDown = true;
    final x = _axisPoint(_box.globalToLocal(event.globalPosition));
    _downIndex = _nearest(x);
    final center = _physical(_position(_displayValues[_downIndex]));
    _downOnThumb = (x - center).abs() <= _skin.thumbSize / 2;
    if (_downOnThumb || !widget.relativeDrag) event.lockMouseDrag();
    if (down.kind == PointerDeviceKind.touch) {
      // 第二指即使落在滑块外也要终止预览，但不能跨窗口取消。
      _stopObserving ??= EventEngin.observe(_observePointer, viewId: down.viewId);
    }
    // 相对拖动须等到手势确定为点击后才定位。
    if (!widget.relativeDrag && !_downOnThumb && down.kind == PointerDeviceKind.mouse) {
      _start(event);
      _seek(event);
    }
  }

  void _start(GestureDetails event, {bool dragging = false}) {
    if (disabled || event.pointer != _pointer) return;
    if (_active) {
      if (dragging && !_dragging) {
        _dragging = true;
        _refresh();
      }
      return;
    }
    FocusUtil.requestFocus(_focusFor(_downIndex), reason: .pointer);
    _active = true;
    _dragging = dragging;
    beginChange(_downIndex);
    _refresh();
  }

  // 点击和默认拖动共用轨道坐标，RTL 和纵向在这里统一换算。
  void _seek(GestureDetails event) {
    if (!_active || event.pointer != _pointer || disabled || _extent == 0) {
      return;
    }
    if (_dragging && _rawValues == null && event.pointerEvent?.kind == PointerDeviceKind.touch) {
      _touchDrag = true;
      _startMotion();
    }
    final x = _axisPoint(_box.globalToLocal(event.globalPosition));
    final fraction = (_physical(x) - _inset) / _extent;
    _update(widget.min + fraction * (widget.max - widget.min));
  }

  void _move(DragEventDetails event) {
    if (!widget.relativeDrag) return _seek(event);
    if (!_dragging || event.pointer != _pointer || disabled || _extent == 0) {
      return;
    }
    final delta = _axisPoint(event.localDelta);
    if (delta == 0) return;
    final current = (_rawValues ?? previewValues)[_activeThumb];
    _update(current + (_reversed ? -delta : delta) / _extent * (widget.max - widget.min));
  }

  void _update(double next) {
    final oldIndex = _activeThumb;
    final raw = updateChange(next);
    _rawValues = _dragging ? (List<double>.of(previewValues)..[_activeThumb] = raw) : null;
    _refresh();
    if (oldIndex != _activeThumb) {
      // 交换端点后，动画起点也要跟着原来的滑块走。
      if (_touchDrag) _from = Offset(_from.dy, _from.dx);
      FocusUtil.requestFocus(_focusFor(_activeThumb), reason: .pointer);
    }
  }

  void _finish(GestureDetails event) {
    if (event.pointer != _pointer) return;
    if (_active) endChange();
    _reset();
    _refresh();
  }

  void _cancel(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (_active) {
      _cancelInteraction();
    } else {
      _reset();
    }
  }

  void _adjust(int index, double next) {
    final hadFocus = _focusFor(index).hasPrimaryFocus;
    if (adjust(index, next) && hadFocus && _activeThumb != index) {
      FocusUtil.requestFocus(_focusFor(_activeThumb));
    }
  }

  bool _handleKey(int index, LogicalKeyboardKey? key) {
    if (disabled || !_focusFor(index).hasPrimaryFocus) return false;
    final forward = _rtl && !_vertical ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight;
    final backward = _rtl && !_vertical ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;
    final amount = values[index];
    final page = math.max(_keyStep, (widget.max - widget.min) / 10);
    final double next;
    if (key == LogicalKeyboardKey.home) {
      next = widget.min;
    } else if (key == LogicalKeyboardKey.end) {
      next = widget.max;
    } else if (key == LogicalKeyboardKey.arrowUp || key == forward) {
      next = _adjacent(amount, true);
    } else if (key == LogicalKeyboardKey.arrowDown || key == backward) {
      next = _adjacent(amount, false);
    } else if (key == LogicalKeyboardKey.pageUp) {
      next = _adjacent(amount, true, pageStep: page);
    } else if (key == LogicalKeyboardKey.pageDown) {
      next = _adjacent(amount, false, pageStep: page);
    } else {
      return false;
    }
    _adjust(index, next);
    return true;
  }

  void _key(KeyEventDetails event) {
    if (_handleKey(0, event.logicalKey)) event.preventDefault();
  }

  SemanticsProperties _semantics(int index) {
    final amount = values[index];
    final increased = _limit(index, _adjacent(amount, true));
    final decreased = _limit(index, _adjacent(amount, false));
    return SemanticsProperties(
      slider: true,
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      enabled: !disabled,
      value: _valueText(index, amount),
      increasedValue: _valueText(index, increased),
      decreasedValue: _valueText(index, decreased),
      onIncrease: disabled || increased == amount ? null : () => _adjust(index, _adjacent(values[index], true)),
      onDecrease: disabled || decreased == amount ? null : () => _adjust(index, _adjacent(values[index], false)),
    );
  }

  void _onThumbFocus(int index, bool focused) {
    if (!focused && _active && index == _activeThumb) {
      return _cancelInteraction();
    }
    _refresh();
  }
}
