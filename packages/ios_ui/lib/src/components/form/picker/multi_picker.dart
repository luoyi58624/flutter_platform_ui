part of 'index.dart';

/// 多列滚轮。columns 为互不影响的列，options 为级联选项，两种方式只传一种。
class IosPickerState<T extends Object> extends PickerState<T> {
  @override
  Widget build(BuildContext context) {
    final theme = const IosPickerThemeData()
        .merge(StyleContext(context).getVar<PickerThemeData>(Tokens.picker))
        .merge(widget.style?.vars?[Tokens.picker] as PickerThemeData?);
    themeData = theme;
    final snapshot = resolved;
    if (snapshot.columns.isEmpty) return const SizedBox.shrink();

    _Wheel wheel(int column) {
      final options = snapshot.columns[column];
      final active = column < snapshot.selected.length;
      final index = active ? options.indexWhere((o) => o.value == snapshot.selected[column]) : 0;
      return .new(
        index: index,
        count: math.max(1, options.length),
        autofocus: column == 0 && widget.autofocus,
        focusNode: focusNodes.putIfAbsent(column, FocusNode.new),
        semanticLabel: switch (widget.columnLabels.elementAtOrNull(column)) {
          String text => text,
          _ => null,
        },
        disabled: !active || widget.disabled || widget.readOnly,
        disabledAt: (i) => options.isEmpty || options[i].disabled,
        textAt: (i) => options.isEmpty ? '—' : options[i].text,
        childAt: (i) => options.isEmpty ? '—' : options[i].label ?? options[i].value.toString(),
        onSelected: (i) => choose(column, options[i].value),
      );
    }

    final wheels = _WheelGroup(
      itemExtent: widget.itemExtent ?? 36,
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
      selectionOverlay: theme.selectionOverlay ?? const IosPickerDefaultSelectionOverlay(),
      itemStyle: widget.itemStyle ?? theme.itemStyle,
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
