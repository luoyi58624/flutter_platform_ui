part of 'index.dart';

extension _MenuHover on _MenuState {
  bool _acceptsHover(ElPointerEventDetails event) =>
      !event.defaultPrevented && (widget.hoverIntent.devices?.contains(event.pointerEvent.kind) ?? true);

  void _cancelHover() {
    _hover?.intent.dispose();
    _hover = null;
    _expiry?.cancel();
    _expiry = null;
  }

  void _enterRow(int index, BuildContext? anchor, ElPointerEventDetails event) {
    if (!_acceptsHover(event) || event.buttons != 0) return;
    if (_open?.index != index && _towardChild(event.globalPosition, event.delta)) return;
    event.requestFocus();
    if (_open?.index == index) {
      _hover?.intent.pointerEntered(open: false);
    } else if (_hover?.index != index) {
      // 切换行立即清理旧分支，只有新分支的展开需要等待。
      _close();
      if (anchor != null) _waitForHover(index, anchor, event.globalPosition);
    }
  }

  // 每层只跟踪一个候选行。移出、切换输入方式或更换数据时直接销毁旧等待。
  void _waitForHover(int index, BuildContext row, Offset point) {
    final config = widget.hoverIntent;
    void open() {
      if (!mounted || !row.mounted || _hover?.index != index) return;
      final node = (row.findRenderObject() as ElRenderView).eventFocus?.node;
      // 零延迟时焦点请求还在本次事件的微任务队列中。
      if ((config.openDelay > Duration.zero && node?.hasPrimaryFocus != true) ||
          ElPopup.maybeOf(_root.context)?.isOpen == false) {
        _cancelHover();
        return;
      }
      _show(index, row);
      if (config.showDuration case final duration?) _expiry = Timer(duration, _close);
    }

    final intent = ElHoverIntentMachine(
      config: config,
      requestOpen: open,
      requestClose: _close,
      rectsOf: () => [
        if (_open case final open?) open.anchor.rect,
        if (_nextScope?.context?.mounted == true) _nextScope!.rect,
      ],
    );
    _hover = (index: index, intent: intent);
    if (config.openDelay <= Duration.zero) return open();
    intent.pointerEntered(position: point);
  }

  void _leavePanel(Offset point) {
    final config = widget.hoverIntent;
    if (config.enterable &&
        _open != null &&
        _nextScope?.context?.mounted == true &&
        _nextScope!.rect.inflate(1).contains(point)) {
      return;
    }
    if (_open == null || _hover == null || (config.closeOnExit && config.closeDelay == Duration.zero)) {
      _close();
    } else {
      _hover!.intent.pointerExited();
    }
    final parent = widget._parent;
    if (parent != null && parent._open?.anchor.nearestScope?.rect.contains(point) == false) {
      parent._leavePanel(point);
    }
  }

  // 沿指针移动方向投影到子菜单近边。左右翻转后仍使用实际面板位置。
  bool _towardChild(Offset point, Offset delta) {
    final config = widget.hoverIntent;
    if (!config.enterable ||
        !config.safePolygon ||
        delta.dx.abs() <= delta.dy.abs() ||
        _open == null ||
        _nextScope?.context?.mounted != true) {
      return false;
    }
    final rect = _nextScope!.rect.inflate(config.safePolygonPadding);
    final distance = (delta.dx > 0 ? rect.left : rect.right) - point.dx;
    if (distance * delta.dx < 0) return false;
    final y = point.dy + distance * delta.dy / delta.dx;
    return y >= rect.top && y <= rect.bottom;
  }
}
