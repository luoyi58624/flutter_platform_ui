part of 'tabs.dart';

/// 水平滚动、分组键盘导航与 tab 语义只作用于标签栏，不改变正文生命周期。
extension _TabsStrip<T> on TabsState<T> {
  Widget _buildStrip(T? active) => Div(
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (widget.tabs.isEmpty) return const SizedBox.shrink();
        if (_width != constraints.maxWidth) {
          _width = constraints.maxWidth;
          _reveal(active);
        }
        final wide =
            widget.equalWidth &&
            constraints.hasBoundedWidth &&
            constraints.maxWidth >= widget.tabs.length * widget.minTabWidth;
        return Scroll(
          primary: false,
          scrollAxis: .horizontal,
          children: [
            SizedBox(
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
    final Style style =
        tab.item.style ??
        widget.tabStyle ??
        widget.tabStyleBuilder?.call(context, tab) ??
        const .new(
          borderRadius: .all(.circular(6)),
          onSelected: .new(color: .new(0xff2861dd), bgColor: .new(0xfff4f7fc)),
          onHover: .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd)),
          onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: -2, outlineColor: .new(0xff2861dd))),
          onDisabled: .new(opacity: .4),
        );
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
