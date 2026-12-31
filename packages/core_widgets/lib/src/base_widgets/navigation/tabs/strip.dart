part of 'tabs.dart';

/// 水平滚动、分组键盘导航与 tab 语义只作用于标签栏，不改变正文生命周期。
extension _TabsStrip<T> on TabsState<T> {
  Widget _buildStrip(TabItem<T>? active) => Div(
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (widget.tabs.isEmpty) return const SizedBox.shrink();
        final wide =
            widget.equalWidth &&
            constraints.hasBoundedWidth &&
            constraints.maxWidth >= widget.tabs.length * widget.minTabWidth;
        final indicator = active == null ? null : widget.buildIndicator(context, active);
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
            itemStyleBuilder: _tabStyle,
            itemBuilder: _buildTab,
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
              child: indicator == null && widget.controller == null
                  ? group
                  : CustomPaint(
                      key: _track,
                      foregroundPainter: indicator == null ? null : _TabPainter(_position, _bounds, indicator),
                      child: group,
                    ),
            ),
          ],
        );
      },
    ),
  );

  TabItemState<T> _tabState(ButtonGroupItemState<T> state) => TabItemState<T>(
    item: widget.tabs[state.index],
    index: state.index,
    selected: state.selected,
    disabled: state.disabled,
  );

  Style _tabStyle(BuildContext context, ButtonGroupItemState<T> state) {
    final tab = _tabState(state);
    final style = tab.item.style ?? widget.tabStyle ?? widget.tabStyleBuilder?.call(context, tab) ?? _defaultTabStyle;
    return style.copyWith(
      minWidth: style.minWidth ?? widget.minTabWidth,
      maxWidth: style.maxWidth ?? widget.maxTabWidth,
      minHeight: style.minHeight ?? widget.minTabHeight,
      alignment: style.alignment ?? Alignment.center,
      userSelect: style.userSelect ?? UserSelect.none,
    );
  }

  /// 沿用按钮组提供的焦点、激活回调与样式，只将角色替换为页签并补上滚动揭示。
  Widget _buildTab(BuildContext context, ButtonGroupItemState<T> state, Div row) {
    final tab = _tabState(state);
    final button = Div(
      key: row.key,
      style: row.style,
      focusNode: row.focusNode,
      autofocus: row.autofocus,
      selected: row.selected,
      disabled: row.disabled,
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        role: .tab,
        selected: row.selected,
        enabled: !row.disabled,
        label: tab.item.semanticLabel,
        onTap: row.semantics!.properties.onTap,
      ),
      event: row.event!.copyWith(
        onFocus: (event) {
          row.event!.onFocus?.call(event);
          _reveal(tab.item.value);
        },
      ),
      child: row.child,
    );
    return KeyedSubtree(
      key: _anchors.putIfAbsent(tab.item.value, GlobalKey.new),
      child: widget.tabBuilder?.call(context, tab, button) ?? button,
    );
  }
}
