part of '../menu.dart';

/// 桌面只在这里处理悬停候选、跨面板的安全区域和左右级联。
class _DesktopMenu extends _MenuInteraction {
  _DesktopMenu(super.menu);

  // 同层可以一边等待新行展开，一边等待旧分支收起。两者不共享计时器。
  int? _hoverTarget;
  Timer? _opening;
  Timer? _closing;
  int? _gapDevice;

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
    event: Event(onPointerEnter: (_) => _retainAncestors()),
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
  Widget buildItem(int index, Style style, Widget content) => row(index, style, content, highlight: _closing == null);

  @override
  Event rowEvent(int index, BuildContext? anchor, _Activate activate) => Event(
    config: const EventConfig(keyboardActivation: .enter),
    onKeyDown: (e) => menu._onRowKey(e, anchor != null, activate),
    onTap: (e) => activate(enter: e.keyEvent != null),
    onPointerDown: (_) => cancelHover(),
    onFocus: (e) => _focusRow(index, anchor, fromPointer: e.focusReason == .pointer),
    onBlur: (_) => _blurRow(index),
    // 面板弹到静止指针下也会产生 enter。只有实际悬停输入才可接管键盘焦点。
    onPointerHover: (e) => _hoverRow(index, anchor, e),
    onPointerExit: (e) {
      // 退场停止命中也会合成移出事件，此时让面板移除时统一归还焦点。
      if (!_acceptsHover(e) || Popup.maybeOf(context)?.isOpen == false) return;
      if (_hoverTarget == index) cancelHover();
      if (!e.hasPrimaryFocus) return;
      if (open?.index == index && _crossingToChild(e.pointerEvent)) return;
      e.unfocus();
    },
  );

  @override
  void cancelHover() {
    _stopTrackingGap();
    _hoverTarget = null;
    _opening?.cancel();
    _opening = null;
  }

  @override
  void cancelPending() {
    cancelHover();
    _closing?.cancel();
    _closing = null;
  }

  /// 先登记悬停候选，等异步聚焦生效后再计时。已由键盘聚焦的行不会再收到 focus。
  void _hoverRow(int index, BuildContext? anchor, PointerEventDetails event) {
    if (!_acceptsHover(event) || event.buttons != 0 || event.pointerEvent.synthesized) return;
    if (_hoverTarget == index && _opening != null) return;
    final focused = event.hasPrimaryFocus;
    if (!focused && open?.index != index && _towardChild(event.globalPosition, event.delta)) return;
    cancelHover();
    if (anchor != null && open?.index != index) {
      _hoverTarget = index;
      if (focused) _waitToOpen(index, anchor);
    }
    if (!focused) event.requestFocus();
  }

  /// 只保护触发行到实际子面板之间的短通道。左右翻转或面板重叠时无需猜测展开方向。
  bool _crossingToChild(PointerEvent event) {
    final scope = menu._nextScope;
    if (scope?.context?.mounted != true || open == null) return false;
    final point = event.position;
    final child = scope!.rect;
    if (child.contains(point)) {
      _stopTrackingGap();
      return true;
    }
    final row = open!.anchor.rect;
    final inGap =
        point.dy >= max(row.top, child.top) &&
        point.dy < min(row.bottom, child.bottom) &&
        ((point.dx >= row.right && point.dx < child.left) || (point.dx >= child.right && point.dx < row.left));
    if (!inGap && !_towardChild(point, event.delta)) return false;
    if (_gapDevice == null) {
      _gapDevice = event.device;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_trackGap);
    }
    return true;
  }

  /// 间隙不属于任何菜单行，途中拐走不会再次触发移出。仅在穿越期间跟踪同一设备。
  void _trackGap(PointerEvent event) {
    if (event.device != _gapDevice) return;
    if (event is PointerHoverEvent && _crossingToChild(event)) return;
    _stopTrackingGap();
    final anchor = open?.anchor;
    if (anchor != null && anchor.hasPrimaryFocus && Popup.maybeOf(context)?.isOpen != false) anchor.unfocus();
  }

  void _stopTrackingGap() {
    if (_gapDevice == null) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackGap);
    _gapDevice = null;
  }

  /// 浮层有独立的焦点域。即使指针直接跳到孙面板，也要保留沿途的每一级分支。
  void _retainAncestors() {
    for (var parent = _parent; parent != null; parent = parent._parent) {
      parent._retainBranch();
    }
  }

  void _retainBranch() {
    _stopTrackingGap();
    if (_closing != null) menu._refresh(cancelPending);
  }

  /// 各种来源的焦点都维护分支，但按下、键盘导航和程序恢复焦点不等于悬停。
  void _focusRow(int index, BuildContext? anchor, {required bool fromPointer}) {
    _retainAncestors();
    if (!fromPointer || _hoverTarget != index) cancelHover();
    if (open?.index == index) {
      _retainBranch();
      return;
    }

    // 如果焦点来自子孙面板，原来的父行不会再次收到 blur，仍须处理本层换焦。
    _waitToClose();
    if (_hoverTarget == index && anchor != null) _waitToOpen(index, anchor);
  }

  /// 同一行内移动不重置等待；实际展开前重新确认面板和焦点仍然有效。
  void _waitToOpen(int index, BuildContext anchor) {
    void show() {
      if (!menu.mounted || !anchor.mounted || Popup.maybeOf(menu._root.context)?.isOpen == false) return cancelHover();
      final node = (anchor.findRenderObject() as RenderDiv).eventFocus?.node;
      if (node?.hasPrimaryFocus != true) return cancelHover();
      cancelPending();
      menu._show(index, anchor);
    }

    final delay = widget.hoverIntent.openDelay;
    if (delay <= Duration.zero) return show();
    _opening = Timer(delay, show);
  }

  void _blurRow(int index) {
    if (_hoverTarget == index) cancelHover();
    final branch = open;
    if (branch == null || branch.index != index) return;
    _stopTrackingGap();
    // 进入独立子面板时，父行失去主焦点，但仍是本层焦点域记住的选项。
    if (branch.anchor.nearestScope?.focusedChild != branch.anchor) _waitToClose();
  }

  /// 只从首次失焦计时。旧分支到期只收起自己的面板，不撤销另一行的展开等待。
  void _waitToClose() {
    if (open == null || _closing != null) return;
    void close() {
      _closing = null;
      menu._popup.currentState?.close();
    }

    final delay = widget.hoverIntent.closeDelay;
    if (delay <= Duration.zero) return close();
    // 旧面板仍可进入，但高亮立即交给新行。
    menu._refresh(() => _closing = Timer(delay, close));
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
