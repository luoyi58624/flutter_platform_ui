part of '../menu.dart';

/// 桌面只在这里处理悬停候选、跨面板的安全区域和左右级联。
class _DesktopMenu extends _MenuInteraction {
  _DesktopMenu(super.menu);

  ({int index, HoverIntentMachine intent})? _hover;
  Timer? _expiry;
  int? _dismissedPointer;

  _DesktopMenu? get _parent => switch (widget._parent?._platform) {
    final _DesktopMenu parent => parent,
    _ => null,
  };

  @override
  void dispose() => cancelPending();

  @override
  Widget buildPanel() => panel(
    list(_MenuRows(widget.style, widget.items, mobile: false)),
    style: widget.style.style,
    event: Event(
      onPointerEnter: (_) {
        if (widget.hoverIntent.enterable) _parent?._hover?.intent.pointerEntered(open: false);
      },
      onPointerExit: (e) => _leavePanel(e.globalPosition),
    ),
  );

  @override
  Widget buildSubmenu(Widget panel, Object group) {
    final item = openedItem;
    final left = Popup.watch(context)?.geometry?.direction == AxisDirection.left;
    final padding = item?.submenuStyle?.style?.padding ?? widget.style.style?.padding;
    return Popup(
      key: menu._popup,
      placement: left ? .leftStart : .rightStart,
      offset: widget.style.submenuOffset ?? Offset.zero,
      crossOffset: open == null ? 0 : open!.row.top - (padding?.resolve(Directionality.of(context)).top ?? 0),
      viewportPadding: widget.viewportPadding,
      preventBack: true,
      onOpenChanged: menu._onOpenChanged,
      builder: (_) => Menu._submenu(item!, menu, null),
      child: panel,
    );
  }

  @override
  Widget buildItem(int index, Style style, Widget content) {
    final child = row(index, style, content);
    if (!widget.items[index].disabled || open == null) return child;
    return Div(
      event: Event(
        onPointerEnter: (e) {
          if (!_towardChild(e.globalPosition, e.delta)) menu._close();
        },
      ),
      child: child,
    );
  }

  @override
  Event rowEvent(int index, BuildContext? anchor, _Activate activate) => Event(
    config: const EventConfig(keyboardActivation: .enter),
    onKeyDown: (e) => menu._onRowKey(e, anchor != null, activate),
    onTap: (e) {
      if (e.keyEvent == null && _dismissedPointer == e.pointer) return;
      activate(enter: e.keyEvent != null);
    },
    onPointerDown: (e) {
      _dismissedPointer = null;
      if (open == null) cancelPending();
      if (_hover?.index == index && widget.hoverIntent.closeOnPress) {
        _dismissedPointer = e.pointer;
        menu._close();
      }
    },
    onFocus: (_) {
      if (open?.index != index && _hover?.index != index) menu._close();
    },
    onPointerEnter: (e) => _enterRow(index, anchor, e),
    onPointerHover: (e) {
      if (_hover?.index == index && open == null) {
        if (_acceptsHover(e)) _hover!.intent.pointerMoved(e.globalPosition);
      } else if (!e.hasPrimaryFocus && e.delta != Offset.zero) {
        _enterRow(index, anchor, e);
      }
    },
    onPointerExit: (e) {
      if (!_acceptsHover(e)) return;
      if (_hover?.index == index && open == null) cancelPending();
      // 退场停止命中也会合成移出事件，此时让面板移除时统一归还焦点。
      if (e.hasPrimaryFocus && Popup.maybeOf(context)?.isOpen != false) e.unfocus();
    },
  );

  @override
  void cancelPending() {
    _hover?.intent.dispose();
    _hover = null;
    _expiry?.cancel();
    _expiry = null;
  }

  void _enterRow(int index, BuildContext? anchor, PointerEventDetails event) {
    if (!_acceptsHover(event) || event.buttons != 0) return;
    if (open?.index != index && _towardChild(event.globalPosition, event.delta)) return;
    event.requestFocus();
    if (open?.index == index) {
      _hover?.intent.pointerEntered(open: false);
    } else if (_hover?.index != index) {
      // 切换行立即清理旧分支，只有新分支的展开需要等待。
      menu._close();
      if (anchor != null) _waitForHover(index, anchor, event.globalPosition);
    }
  }

  // 每层只跟踪一个候选行。移出、切换输入方式或更换数据时直接销毁旧等待。
  void _waitForHover(int index, BuildContext row, Offset point) {
    final config = widget.hoverIntent;
    void show() {
      if (!menu.mounted || !row.mounted || _hover?.index != index) return;
      final node = (row.findRenderObject() as RenderDiv).eventFocus?.node;
      // 零延迟时焦点请求还在本次事件的微任务队列中。
      if ((config.openDelay > Duration.zero && node?.hasPrimaryFocus != true) ||
          Popup.maybeOf(menu._root.context)?.isOpen == false) {
        cancelPending();
        return;
      }
      menu._show(index, row);
      if (config.showDuration case final duration?) _expiry = Timer(duration, menu._close);
    }

    final intent = HoverIntentMachine(
      config: config,
      requestOpen: show,
      requestClose: menu._close,
      rectsOf: () => [
        if (open case final branch?) branch.anchor.rect,
        if (menu._nextScope?.context?.mounted == true) menu._nextScope!.rect,
      ],
    );
    _hover = (index: index, intent: intent);
    if (config.openDelay <= Duration.zero) return show();
    intent.pointerEntered(position: point);
  }

  void _leavePanel(Offset point) {
    final config = widget.hoverIntent;
    if (config.enterable &&
        open != null &&
        menu._nextScope?.context?.mounted == true &&
        menu._nextScope!.rect.inflate(1).contains(point)) {
      return;
    }
    if (open == null || _hover == null || (config.closeOnExit && config.closeDelay == Duration.zero)) {
      menu._close();
    } else {
      _hover!.intent.pointerExited();
    }
    final parent = _parent;
    if (parent != null && parent.open?.anchor.nearestScope?.rect.contains(point) == false) {
      parent._leavePanel(point);
    }
  }

  // 沿指针移动方向投影到子菜单近边。左右翻转后仍使用实际面板位置。
  bool _towardChild(Offset point, Offset delta) {
    final config = widget.hoverIntent;
    if (!config.enterable ||
        !config.safePolygon ||
        delta.dx.abs() <= delta.dy.abs() ||
        open == null ||
        menu._nextScope?.context?.mounted != true) {
      return false;
    }
    final rect = menu._nextScope!.rect.inflate(config.safePolygonPadding);
    final distance = (delta.dx > 0 ? rect.left : rect.right) - point.dx;
    if (distance * delta.dx < 0) return false;
    final y = point.dy + distance * delta.dy / delta.dx;
    return y >= rect.top && y <= rect.bottom;
  }
}
