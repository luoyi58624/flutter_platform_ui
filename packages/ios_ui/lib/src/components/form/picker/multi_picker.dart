part of 'index.dart';

/// 多列滚轮。columns 为互不影响的列，options 为级联选项，两种方式只传一种。
class IosPickerState<T extends Object> extends PickerState<T> {
  @override
  Widget build(BuildContext context) {
    final theme = IosPickerThemeData._of(context, widget.style);
    themeData = theme;
    final snapshot = resolved;
    if (snapshot.columns.isEmpty) return const SizedBox.shrink();

    _Wheel wheel(int column) {
      final options = snapshot.columns[column];
      final selected = snapshot.selected.elementAtOrNull(column);
      return _Wheel.options(
        options,
        options.indexWhere((o) => o.value == selected),
        (value) => choose(column, value),
        autofocus: column == 0 && widget.autofocus,
        focusNode: focusNodes.putIfAbsent(column, FocusNode.new),
        label: widget.columnLabels.elementAtOrNull(column),
        disabled: widget.disabled,
        readOnly: widget.readOnly,
      );
    }

    final wheels = _WheelGroup(
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
      theme: theme,
      columns: [for (var i = 0; i < snapshot.columns.length; i++) wheel(i)],
    );
    if (widget.columnLabels.isEmpty) return wheels;
    return Column(
      mainAxisSize: .min,
      children: [
        Row(
          children: [
            for (var i = 0; i < snapshot.columns.length; i++)
              Expanded(
                child: Div(style: buildLabelStyle(context), child: widget.columnLabels.elementAtOrNull(i)),
              ),
          ],
        ),
        wheels,
      ],
    );
  }
}
