part of 'picker.dart';

/// 一个独立焦点和滚动视口的选择列。
class _PickerColumn<T extends Object> extends StatefulWidget {
  const _PickerColumn({
    required this.picker,
    required this.column,
    required this.options,
    required this.path,
    required this.enabled,
    required this.focusNode,
    required this.extent,
    required this.choose,
    required this.onKey,
  });
  final Picker<T> picker;
  final int column;
  final List<PickerOption<T>> options;
  final List<T> path;
  T? get selected => column < path.length ? path[column] : null;

  /// 同值选项可出现在不同分支。不能让旧的回调选中新路径中的同名项。
  bool sameBranch(List<T> previous) {
    if (picker.options == null || identical(previous, path)) return true;
    if (previous.length < column) return false;
    for (var i = 0; i < column; i++) {
      if (previous[i] != path[i]) return false;
    }
    return true;
  }

  final bool enabled;
  final FocusNode focusNode;
  final double extent;
  final ValueChanged<T> choose;
  final ValueChanged<KeyEventDetails> onKey;
  @override
  State<_PickerColumn<T>> createState() => _PickerColumnState<T>();
}

class _PickerColumnState<T extends Object> extends State<_PickerColumn<T>> {
  int _findIndex() => widget.options.indexWhere((o) => o.value == widget.selected && !o.disabled);
  late int _index = _findIndex();
  double get _offset =>
      math.max(
        0,
        math.min(_index - widget.picker.visibleItemCount ~/ 2, widget.options.length - widget.picker.visibleItemCount),
      ) *
      widget.extent;
  final _scroll = GlobalKey<ScrollState>();
  bool _refreshQueued = false;

  /// 在帧末检查当前项；仍在视口中时保留手动滚动位置，避免每次重建跳回中间。
  void _refresh() {
    if (_refreshQueued) return;
    _refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshQueued = false;
      if (!mounted) return;
      if (_index >= 0 && _scroll.currentState != null) {
        final p = _scroll.currentState!.position;
        final top = _index * widget.extent;
        if (top < p.pixels || top + widget.extent > p.pixels + p.viewportDimension) {
          _scroll.currentState!.jumpTo(_offset.clamp(0.0, p.maxScrollExtent));
        }
      }
    });
  }

  @override
  void didUpdateWidget(_PickerColumn<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 快照重建不代表这一列换了选择；手动滚出视口后，其他列改值不应打断浏览。
    final previous = _index;
    _index = _findIndex();
    if (previous != _index ||
        oldWidget.selected != widget.selected ||
        oldWidget.extent != widget.extent ||
        oldWidget.picker.visibleItemCount != widget.picker.visibleItemCount ||
        !widget.sameBranch(oldWidget.path)) {
      _refresh();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// 虚拟行只消费当前列的快照。点击前复核最新候选，避免级联切换后提交旧行。
  Widget _buildOption(BuildContext context, int index, bool focusVisible) {
    final picker = widget.picker;
    final option = widget.options[index];
    final path = widget.path;
    final selected = option.value == widget.selected;
    final disabled = !widget.enabled || option.disabled;
    final state = PickerOptionState(
      option: option,
      column: widget.column,
      index: index,
      selected: selected,
      disabled: disabled,
      focused: selected && focusVisible,
    );
    void choose({FocusReason reason = FocusReason.programmatic}) {
      // 退场和级联替换后的旧行不能再次聚焦或修改新列。
      if (!mounted ||
          !widget.enabled ||
          !widget.sameBranch(path) ||
          index >= widget.options.length ||
          widget.options[index].disabled ||
          widget.options[index].value != option.value) {
        return;
      }
      FocusUtil.requestFocus(widget.focusNode, reason: reason);
      widget.choose(option.value);
    }

    final style = picker.buildOptionStyle(context, state);
    final row = Div(
      key: ValueKey((widget.column, option.value)),
      selected: selected,
      disabled: disabled,
      style: style,
      event: disabled ? null : Event(onTap: (_) => choose(reason: .pointer)),
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        button: true,
        selected: selected,
        enabled: !disabled,
        label: option.text,
        onTap: disabled ? null : choose,
      ),
      // 父行负责交互和配色；文本截断约束要直接落到承载文字的 Div。
      child: ExcludeSemantics(
        child: Div(
          style: Style(
            maxLines: style.maxLines,
            textOverflow: style.textOverflow,
            softWrap: style.maxLines == 1 ? false : style.softWrap,
          ),
          child: option.label ?? option.value,
        ),
      ),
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
            onFocus: (event) {
              if (event.focusReason != .pointer) _refresh();
            },
          ),
          semantics: Semantics(container: true, explicitChildNodes: true),
          // 在列级 Div 下订阅一次，不让虚拟行各自监听全局输入模式。
          child: Builder(builder: _buildOptions),
        ),
      ],
    );
  }

  Widget _buildOptions(BuildContext context) {
    final visible = Div.of(context).hasFocusVisible;
    return SizedBox(
      height: widget.extent * widget.picker.visibleItemCount,
      child: ExcludeFocus(
        child: Scroll(
          primary: false,
          initialPixels: _offset,
          keepOffset: false,
          key: _scroll,
          child: [
            VirtualList.builder(
              itemExtent: widget.extent,
              itemCount: widget.options.length,
              itemBuilder: (context, index) => _buildOption(context, index, visible),
            ),
          ],
        ),
      ),
    );
  }
}
