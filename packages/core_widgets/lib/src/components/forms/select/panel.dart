part of 'select.dart';

/// 把整列候选按选中行放在目标上，再从中截取可见窗口。窗口上沿相对整列的位移
/// 就是虚拟列表的初始滚动量，不需要先构建选中行或在下一帧跳转。
class _SelectAnchor(
  final int index,
  final int count,
  final double extent,
  final EdgeInsets insets,
  final double maxHeight,
  final bool rtl,
) {
  late double _top, scrollOffset;

  /// 视口、任务栏和键盘只裁剪可见窗口，不平移整列。长列表尽量在选中行两侧均分空间。
  double measure(Rect target, Rect viewport) {
    final origin = target.center.dy - (index + .5) * extent - insets.top;
    final start = math.max(origin, viewport.top);
    final end = math.min(origin + count * extent + insets.vertical, viewport.bottom);
    final height = (end - start).clamp(0.0, maxHeight);
    _top = (target.center.dy - height / 2).clamp(start, math.max(start, end - height));
    scrollOffset = _top - origin;
    return height;
  }

  Offset position(Rect target, Size panel) => .new(rtl ? target.right - panel.width : target.left, _top);
}

/// Popup 在一次展开中复用内容。浮层跟随触发器读取本帧候选，不另排帧尾刷新。
class const _Options({required final WidgetBuilder builder, required super.child}) extends InheritedWidget {
  static Widget build(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Options>()!.builder(context);

  @override
  bool updateShouldNotify(_Options oldWidget) => true;
}

extension _SelectPanel<T extends Object> on SelectState<T> {
  // 原位锚点与实际列表使用同一上限，避免键盘挤压后首帧跳动。
  double get _heightLimit => Style.resolveLength(widget.panelStyle?.maxHeight, double.infinity) ?? menuMaxHeight;

  /// 仅使用业务选中值。悬停和键盘改变的是高亮，不能拖动整个面板。
  _SelectAnchor? _selectionAnchor(BuildContext context, T? value) {
    if (!_open || value == null || widget.multiple || widget.searchable || widget.placement != null) return null;
    final index = _indices[value];
    if (index == null) return null;
    final insets = selectedItemInsets(context);
    if (insets == null) return null;
    final direction = Directionality.of(context);
    return _SelectAnchor(
      index,
      _options.length,
      _extent(context),
      insets.resolve(direction),
      _heightLimit,
      direction == .rtl,
    );
  }

  Widget _panel(BuildContext context) {
    final extent = _anchor?.extent ?? _extent(context);
    final options = _visible;
    final showLeading = _hasLeading || (widget.multiple || value != null) && selectedMark(context) != null;
    final height = math.max(1, options.length) * extent;
    return LayoutBuilder(
      builder: (context, constraints) {
        final minimum = _anchor == null ? math.max(120.0, constraints.minWidth) : constraints.minWidth;
        final width = (Style.resolveLength(widget.panelStyle?.width, constraints.maxWidth) ?? minimum).clamp(
          constraints.minWidth,
          constraints.maxWidth,
        );
        final content = options.isEmpty
            ? Div(
                style: const .new(alignment: .center),
                child: emptyText,
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  // Popup 已测量原位锚点；此处品牌留白也已扣除，拿到的才是候选窗口。
                  final viewport = math.min(height, constraints.maxHeight);
                  final initial = _prepareWindow(extent, viewport, height - viewport);
                  _watchDimensions();
                  return TouchActionScope(
                    scrollKey: _scroll,
                    child: Scroll(
                      primary: false,
                      key: _scroll,
                      initialPixels: initial,
                      keepOffset: false,
                      children: [
                        VirtualList.builder(
                          itemExtent: extent,
                          itemCount: options.length,
                          itemBuilder: (context, index) => _buildOption(context, options, index, showLeading, width),
                        ),
                      ],
                    ),
                  );
                },
              );
        return Div(
          // 先约束整张面板，再让品牌外壳扣除内边距；内部滚动视口获得真实的剩余高度。
          style: .new(minWidth: width, maxWidth: width, maxHeight: _heightLimit),
          child: ExcludeFocus(
            child: buildPanel(
              context,
              Div(
                semantics: .new(container: true, explicitChildNodes: true, role: .menu),
                style: .new(height: height),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }

  /// 选项本身统一处理点击、悬停和语义。前缀占位按整列决定，不随滚动变化。
  Widget _buildOption(BuildContext context, List<SelectOption<T>> options, int index, bool showLeading, double width) {
    final option = options[index];
    final state = SelectOptionState<T>(
      option: option,
      selected: _isSelected(option.value),
      active: index == _active,
      disabled: isOptionDisabled(option),
    );
    final style = buildOptionStyle(context, state);
    const leadingWidth = 24.0, spacing = 12.0;
    final labelWidth = showLeading ? width - leadingWidth - spacing : width;
    final row = Div(
      key: ValueKey(option.value),
      selected: state.selected,
      disabled: state.disabled,
      style: style,
      event: .new(
        onTap: (_) => choose(option.value),
        onPointerHover: (_) {
          if (identical(options, _visible) && !state.disabled && _active != index) {
            _active = index;
            _refresh();
          }
        },
      ),
      semantics: .new(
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
                style: .new(width: leadingWidth, height: 24, iconSize: 24, alignment: .center),
                child: option.leading ?? (state.selected ? selectedMark(context) : null),
              ),
            Expanded(child: _OptionCaption.build(context, options, index, style, labelWidth)),
            if (option.trailing != null) Div(child: option.trailing),
          ],
        ),
      ),
    );
    return TouchAction(enabled: !state.disabled, child: decorateOption(context, state, row));
  }
}
