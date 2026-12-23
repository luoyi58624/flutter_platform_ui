part of '../menu.dart';

/// 桌面只在这里处理悬停候选、跨面板的安全区域和左右级联。
class _DesktopMenu extends _MenuInteraction {
  _DesktopMenu(super.menu);

  // 同层可以一边等待新行展开，一边等待旧分支收起。两者不共享计时器。
  ({int index, Timer timer})? _opening;
  int? _restoring;
  Timer? _closing;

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
    onPointerDown: (_) => _cancelOpen(),
    onFocus: (_) => _focusRow(index, anchor),
    onBlur: (_) => _blurRow(index),
    onPointerEnter: (e) => _enterRow(index, e),
    onPointerHover: (e) {
      if (!e.hasPrimaryFocus && e.delta != Offset.zero) _enterRow(index, e);
    },
    onPointerExit: (e) {
      // 跨过间隙、分隔线和禁用行都没有新焦点，不能主动释放已展开的父行。
      if (!_acceptsHover(e) || open?.index == index) return;
      // 退场停止命中也会合成移出事件，此时让面板移除时统一归还焦点。
      if (e.hasPrimaryFocus && Popup.maybeOf(context)?.isOpen != false) e.unfocus();
    },
  );

  @override
  void restoreFocus(_Branch branch) {
    if (!branch.anchor.hasPrimaryFocus) _restoring = branch.index;
    super.restoreFocus(branch);
  }

  void _cancelOpen() {
    _opening?.timer.cancel();
    _opening = null;
  }

  @override
  void cancelPending() {
    _cancelOpen();
    _closing?.cancel();
    _closing = null;
    _restoring = null;
  }

  /// 指针只申请焦点，不直接驱动开合。指向子面板的斜向移动可以穿过相邻行。
  void _enterRow(int index, PointerEventDetails event) {
    if (!_acceptsHover(event) || event.buttons != 0) return;
    if (open?.index != index && _towardChild(event.globalPosition, event.delta)) return;
    event.requestFocus();
  }

  /// 浮层有独立的焦点域。即使指针直接跳到孙面板，也要保留沿途的每一级分支。
  void _retainAncestors() {
    for (var parent = _parent; parent != null; parent = parent._parent) {
      parent._retainBranch();
    }
  }

  void _retainBranch() {
    if (_closing != null) menu._refresh(cancelPending);
  }

  /// 鼠标、键盘和程序请求都从焦点实际生效的时刻开始计时。
  void _focusRow(int index, BuildContext? anchor) {
    _retainAncestors();
    _cancelOpen();
    final restoring = _restoring == index;
    _restoring = null;
    if (open?.index == index) {
      _retainBranch();
      return;
    }

    // 如果焦点来自子孙面板，原来的父行不会再次收到 blur，仍须处理本层换焦。
    _waitToClose();
    if (anchor == null || restoring) return;
    void show() {
      _opening = null;
      if (!menu.mounted || !anchor.mounted || Popup.maybeOf(menu._root.context)?.isOpen == false) return;
      final node = (anchor.findRenderObject() as RenderDiv).eventFocus?.node;
      if (node?.hasPrimaryFocus != true) return;
      cancelPending();
      menu._show(index, anchor);
    }

    final delay = widget.hoverIntent.openDelay;
    if (delay <= Duration.zero) return show();
    _opening = (index: index, timer: Timer(delay, show));
  }

  void _blurRow(int index) {
    if (_opening?.index == index) _cancelOpen();
    final branch = open;
    if (branch == null || branch.index != index) return;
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
