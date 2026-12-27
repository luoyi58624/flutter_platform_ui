part of '../menu.dart';

/// 触屏的按压滑选、首尾命中区和父行移交。外接鼠标可移焦，但不会悬停展开。
class _MobileMenu extends _MenuInteraction {
  _MobileMenu(super.menu);

  final _scroll = ScrollController(keepScrollOffset: false);
  final _rowKeys = <int, GlobalKey>{};
  _MobileFlight? _flight;

  @override
  void dispose() {
    _endFlight();
    _scroll.dispose();
  }

  @override
  Widget buildPanel() {
    if (_flight != null && menu._popup.currentState?.animation == null) _endFlight();
    final style = widget.style;
    final incoming = widget._incoming;
    // 把上下留白划给首尾行，滑到圆角附近松手时仍能命中命令。
    final padding = style.style?.padding?.resolve(Directionality.of(context));
    final surface = padding == null || padding.vertical == 0
        ? style.style
        : style.style!.copyWith(padding: padding.copyWith(top: 0, bottom: 0));
    Widget content = CustomPaint(
      foregroundPainter: _Thumb(_scroll, ThemeModeProvider.isDark(context), Directionality.of(context) == .rtl),
      child: list(
        _MenuRows(style, widget.items, mobile: true),
        controller: _scroll,
        top: incoming == null ? padding?.top ?? 0 : 0,
        bottom: padding?.bottom ?? 0,
      ),
    );
    if (incoming != null) {
      final divider = widget.items.first.isDivider
          ? null
          : Div(style: _MenuInteraction._line.merge(style.dividerStyle));
      content = incoming.buildCard(content, divider);
    }
    content = TouchActionScope(scrollController: _scroll, child: content);
    if (widget._hasBranches) content = _MobileSubmenu.fadeContents(_flight?.progress, content);
    return panel(content, style: surface, fillWidth: incoming != null);
  }

  @override
  Widget buildSubmenu(Widget panel, Object group) {
    final item = openedItem;
    final flight = _flight;
    final transition = _MobileSubmenu(
      flight: flight,
      width: item?.submenuStyle?.style?.width,
      group: group,
      padding: widget.viewportPadding,
      reducedMotion: MediaQuery.maybeDisableAnimationsOf(context) == true,
    );
    return Popup(
      key: menu._popup,
      placement: .center,
      viewportPadding: EdgeInsets.zero, // 返回区覆盖安全视口，面板内缩由过渡层处理。
      preventBack: true,
      transition: transition,
      onOpenChanged: menu._onOpenChanged,
      builder: (_) => Menu._submenu(item!, menu, flight),
      child: transition.buildParent(panel),
    );
  }

  @override
  Widget buildItem(int index, Style style, Widget content) {
    final item = widget.items[index];
    if (item.disabled) return row(index, style, content);
    if (item.children.isEmpty) {
      final leaf = row(index, style, content);
      return widget.touchSelection ? TouchAction(child: leaf) : leaf;
    }

    final branch = _flight?.branch;
    // 内容移到前景后保持原行的尺寸和焦点节点，不让列表跳动。
    final body = branch != null && branch.index == index
        ? _MenuCell(
            child: SizedBox(
              width: branch.row.width,
              height: max(0, branch.row.height - (style.padding?.vertical ?? 0)),
            ),
          )
        : KeyedSubtree(key: _rowKeys.putIfAbsent(index, GlobalKey.new), child: content);
    final parent = row(
      index,
      style,
      body,
      onOpen: (branch, animation) => _startFlight(branch, _header(item, style, body), animation),
    );
    return widget.touchSelection ? TouchAction(child: parent) : parent;
  }

  @override
  Event rowEvent(int index, bool branch, _Activate activate) => Event(
    config: EventConfig(keyboardActivation: .enter, delayTouchUp: widget.touchSelection ? Duration.zero : null),
    onKeyDown: (e) => menu._onRowKey(e, branch, activate),
    onTap: (e) => activate(
      enter: e.keyEvent != null
          ? .keyboard
          : menu._root.widget.autofocus
          ? .pointer
          : null,
    ),
    onFocus: (_) {
      if (open != null && open?.index != index) menu._close();
    },
    onPointerEnter: _focusRow,
    onPointerHover: (e) {
      if (!e.hasPrimaryFocus && e.delta != Offset.zero) _focusRow(e);
    },
    onPointerExit: (e) {
      if (_acceptsHover(e) && e.hasPrimaryFocus && Popup.maybeOf(context)?.isOpen != false) e.unfocus();
    },
  );

  void _focusRow(PointerEventDetails e) {
    if (open == null && e.buttons == 0 && _acceptsHover(e)) e.requestFocus();
  }

  /// Popup 开始退场时已通知关闭，但这一行到最后一帧才能从浮层交回列表。
  void _onFlight() {
    if (_flight?.progress.isDismissed == true) menu._refresh(_endFlight);
  }

  /// 复用父行的内容子树，不复制标题、图标或自定义组件。首行不占用子命令的键盘焦点。
  Widget _header(MenuItem item, Style style, Widget content) {
    void back() => menu._close(restoreFocus: true);
    final header = _decorate(
      item,
      Div(
        style: style.copyWith(vars: {...?style.vars, _MenuRows.backIconKey: ?widget.backIcon}),
        selected: item.selected,
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          role: SemanticsRole.menuItem,
          expanded: true,
          onTap: back,
        ),
        event: Event(
          config: const EventConfig(delayTouchUp: Duration.zero),
          onTap: (_) => back(),
        ),
        child: content,
      ),
    );
    return ExcludeFocus(child: widget.touchSelection ? TouchAction(child: header) : header);
  }

  /// 收起中途再次打开时，沿用前景中的原行，不能把占位盒当作新的标题。
  void _startFlight(_Branch branch, Widget header, Animation<double> animation) {
    final current = _flight;
    if (current != null && current.branch.index == branch.index && current.progress.parent == animation) return;
    _endFlight();
    final alignment = widget._incoming?.alignment ?? _resolveAlignment();
    _flight = _MobileFlight(branch, header, animation, alignment);
    _flight!.progress.addListener(_onFlight);
  }

  /// 按根菜单在安全区内的实际落点三等分可移动范围，不依赖弹窗翻转前的触点。
  /// 只在展开时取一次，避免缩放或子菜单宽度变化导致中途换边。
  Alignment _resolveAlignment() {
    final root = Overlay.of(context, rootOverlay: true);
    final overlay = root.context.findRenderObject()! as RenderBox;
    final panel = context.findRenderObject()! as RenderBox;
    final bounds = MatrixUtils.transformRect(panel.getTransformTo(overlay), Offset.zero & panel.size);
    final safe = ViewportBounds.overlay(context, overlay.size, root: root);
    final viewport = widget.viewportPadding.deflateRect(safe);
    final travel = viewport.width - bounds.width;
    if (travel <= 0) return Alignment.topCenter;
    final fraction = (bounds.left - viewport.left) / travel;
    if (fraction < 1 / 3) return Alignment.topLeft;
    if (fraction > 2 / 3) return Alignment.topRight;
    return Alignment.topCenter;
  }

  void _endFlight() {
    _flight?.progress
      ?..removeListener(_onFlight)
      ..dispose();
    _flight = null;
  }
}

/// 触屏列表的滚动位置指示条。内容无需滚动时不绘制。
class _Thumb extends CustomPainter {
  _Thumb(this.scroll, this.dark, this.rtl) : super(repaint: scroll);
  final ScrollController scroll;
  final bool dark, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (scroll.positions.length != 1 || !scroll.position.hasContentDimensions) return;
    final max = scroll.position.maxScrollExtent;
    if (max <= 0) return;
    final h = size.height * size.height / (size.height + max);
    final y = (size.height - h) * (scroll.offset / max).clamp(0, 1);
    final rect = Rect.fromLTWH(rtl ? 2 : size.width - 5, y, 3, h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      Paint()..color = dark ? const Color(0x66ffffff) : const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(_Thumb old) => scroll != old.scroll || dark != old.dark || rtl != old.rtl;
}
