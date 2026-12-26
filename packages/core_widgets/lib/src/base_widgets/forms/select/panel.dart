part of 'select.dart';

/// 弹层保留自己的重建入口，查询或值更新不依赖触发器重建。
extension _SelectPanel<T extends Object> on SelectState<T> {
  Widget _panel(BuildContext context) => ValueListenableBuilder(
    valueListenable: _revision,
    builder: (context, _, _) {
      final extent = _extent(context);
      final options = _visible;
      final selected = values.toSet();
      final showLeading = widget.multiple || selected.isNotEmpty || _hasLeading;
      final height = math.min(widget.menuMaxHeight, math.max(1, options.length) * extent);
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = (widget.menuWidth ?? math.max(120.0, constraints.minWidth)).clamp(
            constraints.minWidth,
            constraints.maxWidth,
          );
          final content = options.isEmpty
              ? Div(
                  style: const Style(alignment: .center),
                  child: widget.emptyText,
                )
              : TouchActionScope(
                  scrollController: _scroll,
                  child: Scroll.sliver(
                    primary: false,
                    controller: _scroll,
                    slivers: [
                      SliverFixedExtentList.builder(
                        itemExtent: extent,
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final option = options[index];
                          return _buildOption(context, option, index, selected.contains(option.value), showLeading);
                        },
                      ),
                    ],
                  ),
                );
          return SizedBox(
            width: width,
            child: ExcludeFocus(
              child: widget.buildPanel(
                context,
                Div(
                  semantics: Semantics(container: true, explicitChildNodes: true, role: .menu),
                  style: Style(height: height),
                  child: content,
                ),
              ),
            ),
          );
        },
      );
    },
  );

  /// 选项本身统一处理点击、悬停和语义。前缀占位按整列决定，不随滚动变化。
  Widget _buildOption(BuildContext context, SelectOption<T> option, int index, bool selected, bool showLeading) {
    final state = SelectOptionState<T>(
      option: option,
      index: index,
      selected: selected,
      active: index == _active,
      disabled: isOptionDisabled(option),
    );
    final row = Div(
      key: ValueKey(option.value),
      selected: state.selected,
      disabled: state.disabled,
      style: widget.buildOptionStyle(context, state),
      event: Event(
        config: EventConfig(delayTouchUp: Duration.zero),
        onTap: (_) => choose(option.value),
        onPointerHover: (_) {
          if (!state.disabled && _active != index) {
            _active = index;
            _refresh();
          }
        },
      ),
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        role: .menuItem,
        selected: state.selected,
        enabled: !state.disabled,
        label: option.text,
        onTap: state.disabled ? null : () => choose(option.value),
      ),
      child: ExcludeSemantics(
        child: Row(
          spacing: 12,
          children: [
            if (showLeading)
              Div(
                style: Style(width: 24, height: 24, iconSize: 24, alignment: .center),
                child: option.leading ?? (state.selected ? widget.selectedMark(context) : null),
              ),
            Expanded(
              child: Div(
                style: Style(maxLines: 1, textOverflow: .ellipsis),
                child: option.label ?? option.value,
              ),
            ),
            if (option.trailing != null) Div(child: option.trailing),
          ],
        ),
      ),
    );
    return TouchAction(enabled: !state.disabled, child: widget.decorateOption(context, state, row));
  }
}
