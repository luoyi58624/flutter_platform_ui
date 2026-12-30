part of 'picker.dart';

/// 多列滚轮。columns 为互不影响的列，options 为级联选项，两种方式只传一种。
class CupertinoMultiPicker<T extends Object> extends Picker<T> {
  /// 提交的是完整业务值路径。切换父项时根据新分支重新解析后续列。
  const CupertinoMultiPicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.columns,
    super.options,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.visibleItemCount = 5,
    super.itemExtent = 36,
    super.style,
    this.semanticLabels = const [],
    this.selectionOverlay = const CupertinoPickerDefaultSelectionOverlay(),
  }) : assert(visibleItemCount % 2 == 1);

  /// 按列排列的读屏标签。
  final List<String> semanticLabels;

  /// 跨列共享的选中装饰。
  final Widget? selectionOverlay;

  @override
  PickerState<T> createState() => _MultiPickerState<T>();
}

class _MultiPickerState<T extends Object> extends PickerState<T> {
  final _nodes = <int, FocusNode>{};

  @override
  void focusColumn(int column) => _nodes[column]?.requestFocus();

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget as CupertinoMultiPicker<T>;
    final snapshot = resolved;
    if (snapshot.columns.isEmpty) return const SizedBox.shrink();

    _Wheel wheel(int column) {
      final options = snapshot.columns[column];
      final active = column < snapshot.selected.length;
      final index = active ? options.indexWhere((o) => o.value == snapshot.selected[column]) : 0;
      return .new(
        index: index,
        count: math.max(1, options.length),
        autofocus: column == 0 && config.autofocus,
        focusNode: _nodes.putIfAbsent(column, FocusNode.new),
        semanticLabel: config.semanticLabels.elementAtOrNull(column),
        disabled: !active || config.disabled || config.readOnly,
        disabledAt: (i) => options.isEmpty || options[i].disabled,
        textAt: (i) => options.isEmpty ? '—' : options[i].text,
        childAt: (i) => options.isEmpty ? '—' : options[i].label ?? options[i].value.toString(),
        onSelected: (i) => choose(column, options[i].value),
      );
    }

    return _WheelGroup(
      itemExtent: config.itemExtent,
      visibleItemCount: config.visibleItemCount,
      style: config.style,
      selectionOverlay: config.selectionOverlay,
      columns: [for (var i = 0; i < snapshot.columns.length; i++) wheel(i)],
    );
  }
}
