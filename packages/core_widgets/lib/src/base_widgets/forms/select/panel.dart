part of 'select.dart';

/// 弹层保留自己的重建入口，查询或值更新不依赖触发器重建。
extension _SelectPanel<T extends Object> on SelectState<T> {
  Widget _panel(BuildContext context) => ValueListenableBuilder(
    valueListenable: _revision,
    builder: (context, _, _) {
      final extent = _extent(context);
      final options = _visible;
      final selected = values.toSet();
      final showLeading =
          _hasLeading || (widget.multiple || selected.isNotEmpty) && widget.selectedMark(context) != null;
      final height = math.max(1, options.length) * extent;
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
                    physics: _panelPhysics,
                    slivers: [
                      SliverFixedExtentList.builder(
                        itemExtent: extent,
                        itemCount: options.length,
                        itemBuilder: (context, index) =>
                            _buildOption(context, options, index, selected, showLeading, width),
                      ),
                    ],
                  ),
                );
          return flutter.ConstrainedBox(
            // 先约束整张面板，再让品牌外壳扣除内边距；内部滚动视口获得真实的剩余高度。
            constraints: BoxConstraints(minWidth: width, maxWidth: width, maxHeight: widget.menuMaxHeight),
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
  Widget _buildOption(
    BuildContext context,
    List<SelectOption<T>> options,
    int index,
    Set<T> selected,
    bool showLeading,
    double width,
  ) {
    final option = options[index];
    final state = SelectOptionState<T>(
      option: option,
      index: index,
      selected: selected.contains(option.value),
      active: index == _active,
      disabled: isOptionDisabled(option),
    );
    final style = widget.buildOptionStyle(context, state);
    const leadingWidth = 24.0, spacing = 12.0;
    final labelWidth = showLeading ? width - leadingWidth - spacing : width;
    final row = Div(
      key: ValueKey(option.value),
      selected: state.selected,
      disabled: state.disabled,
      style: style,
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
          spacing: spacing,
          children: [
            if (showLeading)
              Div(
                style: Style(width: leadingWidth, height: 24, iconSize: 24, alignment: .center),
                child: option.leading ?? (state.selected ? widget.selectedMark(context) : null),
              ),
            Expanded(child: _OptionCaption.build(context, options, index, style, labelWidth)),
            if (option.trailing != null) Div(child: option.trailing),
          ],
        ),
      ),
    );
    return TouchAction(enabled: !state.disabled, child: widget.decorateOption(context, state, row));
  }
}

/// 键盘或字号改变面板几何时，随视口布局一起定位高亮。不能等绘制后再 jumpTo：
/// 旧行此时仍在屏幕上，但命中已按新偏移计算。普通拖动、滚轮和惯性沿用原物理。
final class _SelectPanelPhysics extends ScrollPhysics {
  const _SelectPanelPhysics(this.owner, {super.parent});
  final SelectState<Object> owner;

  @override
  _SelectPanelPhysics applyTo(ScrollPhysics? ancestor) => _SelectPanelPhysics(owner, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    final offset = super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
    if (isScrolling || !owner.mounted || !owner.isOpen || owner._active < 0) return offset;
    if (oldPosition.viewportDimension == newPosition.viewportDimension &&
        oldPosition.maxScrollExtent == newPosition.maxScrollExtent) {
      return offset;
    }
    return owner._offsetFor(newPosition, offset);
  }
}
