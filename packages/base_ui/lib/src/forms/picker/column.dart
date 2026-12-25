part of 'picker.dart';

/// 一个独立焦点和滚动视口的选择列。
class _PickerColumn<T extends Object> extends StatefulWidget {
  const _PickerColumn({
    required this.picker,
    required this.column,
    required this.options,
    required this.selected,
    required this.enabled,
    required this.focusNode,
    required this.extent,
    required this.choose,
    required this.onKey,
  });
  final Picker<T> picker;
  final int column;
  final List<PickerOption<T>> options;
  final T? selected;
  final bool enabled;
  final FocusNode focusNode;
  final double extent;
  final ValueChanged<T> choose;
  final ValueChanged<KeyEventDetails> onKey;
  @override
  State<_PickerColumn<T>> createState() => _PickerColumnState<T>();
}

class _PickerColumnState<T extends Object> extends State<_PickerColumn<T>> {
  int get _index => widget.options.indexWhere((o) => o.value == widget.selected && !o.disabled);
  double get _offset =>
      math.max(
        0,
        math.min(_index - widget.picker.visibleItemCount ~/ 2, widget.options.length - widget.picker.visibleItemCount),
      ) *
      widget.extent;
  late final _scroll = ScrollController(initialScrollOffset: _offset, keepScrollOffset: false);
  bool _refreshQueued = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_highlightChanged);
  }

  void _highlightChanged(FocusHighlightMode mode) {
    if (widget.focusNode.hasFocus) _refresh();
  }

  /// 在帧末检查当前项；仍在视口中时保留手动滚动位置，避免每次重建跳回中间。
  void _refresh() {
    if (_refreshQueued) return;
    _refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshQueued = false;
      if (!mounted) return;
      if (_index >= 0 && _scroll.hasClients) {
        final p = _scroll.position;
        final top = _index * widget.extent;
        if (top < p.pixels || top + widget.extent > p.pixels + p.viewportDimension) {
          _scroll.jumpTo(_offset.clamp(0.0, p.maxScrollExtent));
        }
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(_PickerColumn<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.extent != widget.extent ||
        !identical(oldWidget.options, widget.options)) {
      _refresh();
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_highlightChanged);
    _scroll.dispose();
    super.dispose();
  }

  /// 虚拟行只消费当前列的快照。点击前复核最新候选，避免级联切换后提交旧行。
  Widget _buildOption(BuildContext context, int index) {
    final picker = widget.picker;
    final option = widget.options[index];
    final selected = option.value == widget.selected;
    final disabled = !widget.enabled || option.disabled;
    final state = PickerOptionState(
      option: option,
      column: widget.column,
      index: index,
      selected: selected,
      disabled: disabled,
      focused: selected && widget.focusNode.hasFocus && FocusManager.instance.highlightMode == .traditional,
    );
    void choose() {
      // 退场和级联替换后的旧行不能再次聚焦或修改新列。
      if (!mounted || !widget.enabled || !widget.options.any((o) => !o.disabled && o.value == option.value)) {
        return;
      }
      widget.focusNode.requestFocus();
      widget.choose(option.value);
    }

    final row = Div(
      key: ValueKey((widget.column, option.value)),
      selected: selected,
      disabled: disabled,
      style: picker.buildOptionStyle(context, state),
      event: disabled ? null : Event(onTap: (_) => choose()),
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        button: true,
        selected: selected,
        enabled: !disabled,
        label: option.text,
        onTap: disabled ? null : choose,
      ),
      child: ExcludeSemantics(child: Div(child: option.label ?? option.value)),
    );
    return picker.decorateOption(context, state, row);
  }

  @override
  Widget build(BuildContext context) {
    final picker = widget.picker;
    return Column(
      mainAxisSize: .min,
      children: [
        if (widget.column < picker.columnLabels.length)
          Div(style: picker.buildLabelStyle(context), child: picker.columnLabels[widget.column]),
        Div(
          focusNode: widget.focusNode,
          autofocus: picker.autofocus && widget.column == 0,
          disabled: picker.disabled || widget.selected == null,
          event: Event(
            onKeyDown: widget.onKey,
            onKeyRepeat: widget.onKey,
            onFocus: (_) => _refresh(),
            onBlur: (_) => _refresh(),
          ),
          semantics: Semantics(container: true, explicitChildNodes: true),
          child: SizedBox(
            height: widget.extent * picker.visibleItemCount,
            child: ExcludeFocus(
              child: Scroll.sliver(
                primary: false,
                controller: _scroll,
                slivers: [
                  SliverFixedExtentList.builder(
                    itemExtent: widget.extent,
                    itemCount: widget.options.length,
                    itemBuilder: _buildOption,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
