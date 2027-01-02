part of 'tabs.dart';

/// 水平滚动、分组键盘导航与 tab 语义只作用于标签栏，不改变正文生命周期。
extension _TabsStrip<T> on TabsState<T> {
  Widget _buildStrip(TabItem<T>? active) => Div(
    // 可跨过相邻项的圆形反馈只能画在标题栏内。内容放得下时 Scroll 本身不会裁剪。
    style: const .new(clipBehavior: .hardEdge),
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (widget.tabs.isEmpty) return const SizedBox.shrink();
        _available = constraints.maxWidth;
        assert(minTabWidth > 0 && minTabWidth.isFinite && _maxTabWidth >= minTabWidth);
        final wide =
            equalWidth && constraints.hasBoundedWidth && constraints.maxWidth >= widget.tabs.length * minTabWidth;
        final indicator = active == null ? null : buildIndicator(context, active);
        final animated = indicator != null || widget.controller != null;
        // tabBar 的直接语义子节点必须是 tab，不能把滚动视口包含进来。
        final group = Div(
          semantics: const .new(container: true, explicitChildNodes: true, role: .tabBar),
          style: wide ? .new(width: math.min(constraints.maxWidth, widget.tabs.length * _maxTabWidth)) : null,
          child: ButtonGroup<T?>.single(
            mandatory: true,
            block: wide,
            modelValue: _stripModel,
            disabled: widget.disabled,
            autofocus: widget.autofocus,
            children: [for (final tab in widget.tabs) .new(value: tab.value, label: tab.label, disabled: tab.disabled)],
            itemBuilder: (context, index, row) => _buildTab(context, index, row, animated),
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
              return buildViewport(context, child!);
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
    final item = tab.item.style ?? widget.tabStyle ?? _style.merge(buildTabStyle(context, tab));
    return item.copyWith(
      minWidth: tab.item.style?.minWidth ?? minTabWidth,
      maxWidth: tab.item.style?.maxWidth ?? _maxTabWidth,
      minHeight: item.minHeight ?? _style.minHeight,
      alignment: item.alignment ?? Alignment.center,
      userSelect: item.userSelect ?? UserSelect.none,
    );
  }

  /// 沿用按钮组的焦点与激活回调。标题变色不改变选中语义，也不触发翻页。
  Widget _buildTab(BuildContext context, int index, Div row, bool animated) {
    final item = widget.tabs[index];
    final key = _anchors.putIfAbsent(item.value, GlobalKey.new);
    // 回退到首项时，点击已显示的页签也要提交，而不只是监听选值变化。
    void activate([TapEventDetails? event]) {
      if (event?.defaultPrevented != true) _choose(item.value);
    }

    final semantics = Semantics(
      container: true,
      mergeDescendants: true,
      role: .tab,
      selected: row.selected,
      enabled: !row.disabled,
      label: item.semanticLabel,
      onTap: row.disabled ? null : activate,
    );
    final event = row.event!.copyWith(
      onTap: activate,
      onFocus: (event) {
        row.event!.onFocus?.call(event);
        _reveal(item.value);
      },
    );
    Widget build(BuildContext context, [double? progress]) {
      final TabItemState<T> tab = (
        item: item,
        index: index,
        selected: row.selected,
        disabled: row.disabled,
        progress: progress ?? (row.selected ? 1 : 0),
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
      return buildTab(context, tab, button);
    }

    if (!animated || row.disabled) {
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
