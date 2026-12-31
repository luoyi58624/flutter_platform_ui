part of 'tabs.dart';

/// 水平滚动、分组键盘导航与 tab 语义只作用于标签栏，不改变正文生命周期。
extension _TabsStrip<T> on TabsState<T> {
  Widget _buildStrip(TabItem<T>? active) => Div(
    // 可跨过相邻项的圆形反馈只能画在标题栏内。内容放得下时 Scroll 本身不会裁剪。
    style: const .new(clipBehavior: .hardEdge),
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (widget.tabs.isEmpty) return const SizedBox.shrink();
        final wide =
            widget.equalWidth &&
            constraints.hasBoundedWidth &&
            constraints.maxWidth >= widget.tabs.length * widget.minTabWidth;
        final indicator = active == null ? null : widget.buildIndicator(context, active);
        final animated = indicator != null || widget.controller != null;
        final group = SizedBox(
          width: wide ? math.min(constraints.maxWidth, widget.tabs.length * widget.maxTabWidth) : null,
          child: ButtonGroup<T>.single(
            inheritTheme: false,
            semantics: Semantics(container: true, explicitChildNodes: true, role: .tabBar),
            block: wide,
            modelValue: _stripModel,
            disabled: widget.disabled,
            autofocus: widget.autofocus,
            items: [
              for (final tab in widget.tabs)
                ButtonGroupItem(
                  value: tab.value,
                  child: tab.label,
                  disabled: tab.disabled,
                  semanticLabel: tab.semanticLabel,
                  onPressed: () => _choose(tab.value),
                ),
            ],
            itemBuilder: (context, state, row) => _buildTab(context, state, row, animated),
          ),
        );
        return Scroll(
          primary: false,
          scrollAxis: .horizontal,
          // 默认横向滚动条和选中指示器在同一条底边，不能在滑动时互相覆盖。
          scrollbar: indicator == null ? null : const NoScrollbar(),
          builder: (context, viewport) => ValueListenableBuilder(
            valueListenable: Scroll.of(context).dimensions,
            child: viewport,
            builder: (_, range, child) {
              // 窗口宽度或字号改变会影响真实行程。单纯滚动标题栏不重置它。
              if (range != null && _range != range) {
                _range = range;
                _reveal(active?.value);
              }
              return widget.buildViewport(context, child!);
            },
          ),
          children: [
            Div(
              style: .new(
                minWidth: constraints.hasBoundedWidth ? constraints.maxWidth : null,
                widthFactor: 1,
                heightFactor: 1,
                alignment: widget.alignment.resolve(Directionality.of(context)),
              ),
              child: indicator == null
                  ? group
                  : CustomPaint(
                      key: _track,
                      foregroundPainter: _TabPainter(_position, _bounds, indicator),
                      child: group,
                    ),
            ),
          ],
        );
      },
    ),
  );

  Style _tabStyle(BuildContext context, TabItemState<T> tab) {
    final style = tab.item.style ?? widget.tabStyle ?? widget.tabStyleBuilder?.call(context, tab) ?? _defaultTabStyle;
    return style.copyWith(
      minWidth: style.minWidth ?? widget.minTabWidth,
      maxWidth: style.maxWidth ?? widget.maxTabWidth,
      minHeight: style.minHeight ?? widget.minTabHeight,
      alignment: style.alignment ?? Alignment.center,
      userSelect: style.userSelect ?? UserSelect.none,
    );
  }

  /// 沿用按钮组的焦点与激活回调。标题变色不改变选中语义，也不触发翻页。
  Widget _buildTab(BuildContext context, ButtonGroupItemState<T> state, Div row, bool animated) {
    final index = state.index;
    final item = widget.tabs[index];
    final key = _anchors.putIfAbsent(item.value, GlobalKey.new);
    final semantics = Semantics(
      container: true,
      mergeDescendants: true,
      role: .tab,
      selected: row.selected,
      enabled: !row.disabled,
      label: item.semanticLabel,
      onTap: row.semantics!.properties.onTap,
    );
    final event = row.event!.copyWith(
      onFocus: (event) {
        row.event!.onFocus?.call(event);
        _reveal(item.value);
      },
    );
    Widget build(BuildContext context, [double? progress]) {
      final tab = TabItemState<T>(
        item: item,
        index: index,
        selected: row.selected,
        disabled: row.disabled,
        progress: progress,
      );
      final button = Div(
        key: row.key,
        style: _tabStyle(context, tab),
        focusNode: row.focusNode,
        autofocus: row.autofocus,
        selected: row.selected,
        disabled: row.disabled,
        semantics: semantics,
        event: event,
        child: row.child,
      );
      return widget.tabBuilder?.call(context, tab, button) ?? button;
    }

    if (!animated || row.disabled || (widget.tabStyleBuilder == null && widget.tabBuilder == null)) {
      return KeyedSubtree(key: key, child: build(context));
    }
    // 只更新滑块途经的相邻标题，其余标题沿用同一份子树。
    return ValueListenableBuilder(
      key: key,
      valueListenable: _position,
      child: build(context, 0),
      builder: (context, page, idle) {
        final distance = (page - index).abs();
        return distance >= 1 ? idle! : build(context, 1 - distance);
      },
    );
  }
}
