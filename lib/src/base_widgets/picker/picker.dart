import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../cores/div/index.dart';
import '../../cores/form/index.dart' show FormModelValueMixin;
import '../../cores/scroll/index.dart';
import '../../official_widgets.dart';
import '../../widgets/model_value.dart';

/// 级联选择节点。同一列的业务值须唯一，children 表示选择此项后显示的下一列。
@immutable
class const PickerOption<T extends Object>({
  /// 同列内唯一的业务值。
  required final T value,

  /// 默认显示业务值，也可传入自定义内容。
  final Object? label,

  /// 禁用项不参与用户选择和无效值回退。
  final bool disabled = false,

  /// [label] 是自定义组件时的读屏名称。
  final String? semanticLabel,

  /// 级联模式下，选中本项后展示的下一列。
  final List<PickerOption<T>> children = const [],
}) {
  /// 自定义内容的读屏名称；普通文字默认直接使用 label。
  String get text => semanticLabel ?? (label is String || label is num ? '$label' : '$value');
}

/// 一次解析的不可变快照。无可用项的列会截断 selected，但不篡改外部业务模型。
@immutable
class PickerResolution<T extends Object> {
  PickerResolution({required List<List<PickerOption<T>>> columns, required List<T> selected})
    : columns = List.unmodifiable(columns.map((c) => List<PickerOption<T>>.unmodifiable(c))),
      selected = List.unmodifiable(selected);

  /// 当前路径下的候选列和已解析的有效选择前缀。
  final List<List<PickerOption<T>>> columns;
  final List<T> selected;
}

/// 选项的只读外观状态；品牌层不接管选择或焦点。
@immutable
class const PickerOptionState<T extends Object>({
  /// 当前行的业务数据。
  required final PickerOption<T> option,

  /// 从零开始的列号和列内索引。
  required final int column,
  required final int index,

  /// 是否为当前列解析后的选中项，可能是未提交的回退值。
  required final bool selected,

  /// 当前行是否禁止交互，包含只读状态。
  required final bool disabled,

  /// 所在列具有键盘焦点且当前行选中。
  required final bool focused,
});

/// 独立滚动的多列选择器。options 提供级联树，columns 提供互不关联的列，二选一。
/// 未提供或无效的值仅在界面回退到首个启用项；用户选择后才提交完整有效路径。
class Picker<T extends Object> extends ModelValue<List<T>> {
  const Picker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.options,
    this.columns,
    this.columnLabels = const [],
    this.disabled = false,
    this.readOnly = false,
    this.autofocus = false,
    this.visibleItemCount = 5,
    this.itemExtent = 48,
    this.style,
    this.labelStyle,
    this.itemStyle,
  }) : assert((options == null) != (columns == null), 'options 与 columns 必须提供且只提供一个'),
       assert(visibleItemCount > 0),
       assert(itemExtent > 0 && itemExtent < double.infinity);

  /// 级联树或独立列；不要原地修改，重建时传入新快照。
  final List<PickerOption<T>>? options;
  final List<List<PickerOption<T>>>? columns;

  /// 按列显示的标题，自定义 Widget 可自行提供读屏名称。
  final List<Object> columnLabels;

  /// 禁用不可聚焦；只读可阅读但不能修改。
  final bool disabled, readOnly;

  /// 初次挂载时请求第一列的焦点。
  final bool autofocus;

  /// 可视行数与最小行高；大字号至少保持 scale(24)+24。
  final int visibleItemCount;
  final double itemExtent;

  /// 容器、标题和行的局部外观，优先于品牌默认值。
  final Style? style, labelStyle, itemStyle;

  /// 解析合法路径，不写回传入集合或外部模型。
  PickerResolution<T> resolve(List<T> requested) {
    final result = <List<PickerOption<T>>>[];
    final selected = <T>[];
    var current = options;
    final visited = <List<PickerOption<T>>>{};
    var index = 0;
    while (columns != null ? index < columns!.length : current != null && current.isNotEmpty) {
      final choices = columns != null ? columns![index] : current!;
      if (columns == null && !visited.add(choices)) {
        throw ArgumentError('Picker.options 不能包含循环引用');
      }
      assert(choices.map((o) => o.value).toSet().length == choices.length, 'Picker 同列业务值必须唯一');
      result.add(choices);
      if (selected.length == index) {
        final requestedValue = requested.length > index ? requested[index] : null;
        final choice =
            choices.where((o) => !o.disabled && o.value == requestedValue).firstOrNull ??
            choices.where((o) => !o.disabled).firstOrNull;
        if (choice != null) {
          selected.add(choice.value);
          current = choice.children;
        } else {
          current = null;
        }
      }
      index++;
    }
    return PickerResolution(columns: result, selected: selected);
  }

  /// 默认只安排标题布局，文字样式沿用上层设置。
  Style buildLabelStyle(BuildContext context) => const Style(minHeight: 32, alignment: .center).merge(labelStyle);

  /// 行的选中和禁用状态由基础层传给 [Div]，配色由 [itemStyle] 或包装层提供。
  Style buildOptionStyle(BuildContext context, PickerOptionState<T> option) =>
      const Style(alignment: .center, userSelect: .none, textOverflow: .ellipsis, maxLines: 1).merge(itemStyle);

  /// 装饰已有交互的选项，例如波纹，不建立第二个点击或焦点节点。
  Widget decorateOption(BuildContext context, PickerOptionState<T> option, Div row) => row;

  @override
  PickerState<T> createState() => PickerState<T>();
}

/// 统一的值/表单与级联操作入口，供自定义外观和测试调用。
class PickerState<T extends Object> extends State<Picker<T>>
    with ModelValueMixin<Picker<T>, List<T>>, FormModelValueMixin<Picker<T>, List<T>> {
  final _focus = <int, FocusNode>{};

  @override
  List<T> get defaultValue => <T>[];

  /// 当前有效路径；原始 value 可保留无效/禁用的外部值，解析不隐式触发回写。
  PickerResolution<T> get resolved => widget.resolve(value);

  /// 聚焦指定可用列。每列只有一个键盘遍历入口，不因虚拟行回收而丢失焦点。
  void focusColumn(int column) => _focus[column]?.requestFocus();

  /// 提交本列并联动下游；父列改变时放弃旧子路径，重新选取有效的首项。
  void choose(int column, T next) {
    if (!mounted || widget.disabled || widget.readOnly) return;
    final current = resolved;
    if (column < 0 || column >= current.columns.length || column >= current.selected.length) return;
    if (!current.columns[column].any((o) => !o.disabled && o.value == next)) return;
    // 界面的回退项未必已写入模型。再次点同一父项时保留有效子路径，不能重新选第一个子项。
    if (current.selected[column] == next) {
      if (!listEquals(value, current.selected)) setValue(current.selected);
      return;
    }
    final requested = widget.columns != null
        ? (List<T>.of(current.selected)..[column] = next)
        : <T>[...current.selected.take(column), next];
    final selected = widget.resolve(requested).selected;
    if (!listEquals(value, selected)) setValue(selected);
  }

  /// 上下/Home/End 直接选择本列；左右按阅读方向跨列，跳过没有有效选择的列。
  void _key(KeyEventDetails event, int column) {
    if (widget.disabled || widget.readOnly || event.defaultPrevented) return;
    final current = resolved;
    if (column >= current.selected.length) return;
    final choices = current.columns[column].where((o) => !o.disabled).toList();
    final key = event.logicalKey;
    final index = choices.indexWhere((o) => o.value == current.selected[column]);
    if ([
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
    ].contains(key)) {
      final next = key == LogicalKeyboardKey.home
          ? 0
          : key == LogicalKeyboardKey.end
          ? choices.length - 1
          : (index + (key == LogicalKeyboardKey.arrowDown ? 1 : -1)) % choices.length;
      choose(column, choices[next].value);
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      final rtl = Directionality.of(context) == .rtl;
      final direction = (key == LogicalKeyboardKey.arrowRight ? 1 : -1) * (rtl ? -1 : 1);
      final next = column + direction;
      if (next >= 0 && next < current.selected.length) focusColumn(next);
    } else {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
  }

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = resolved;
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final extent = math.max(widget.itemExtent, scaler.scale(24) + 24);
    return Div(
      style: widget.style,
      semantics: Semantics(container: true, explicitChildNodes: true),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          for (final (index, options) in data.columns.indexed)
            Expanded(
              key: ValueKey(index),
              child: _PickerColumn<T>(
                picker: widget,
                column: index,
                options: options,
                selected: index < data.selected.length ? data.selected[index] : null,
                enabled: !widget.disabled && !widget.readOnly && index < data.selected.length,
                focusNode: _focus.putIfAbsent(index, () => FocusNode(debugLabel: 'Picker column $index')),
                extent: extent,
                choose: (value) => choose(index, value),
                onKey: (e) => _key(e, index),
              ),
            ),
        ],
      ),
    );
  }
}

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
                    itemBuilder: (context, index) {
                      final option = widget.options[index];
                      final selected = option.value == widget.selected;
                      final disabled = !widget.enabled || option.disabled;
                      final state = PickerOptionState(
                        option: option,
                        column: widget.column,
                        index: index,
                        selected: selected,
                        disabled: disabled,
                        focused:
                            selected &&
                            widget.focusNode.hasFocus &&
                            FocusManager.instance.highlightMode == .traditional,
                      );
                      void choose() {
                        // 退场和级联替换后的旧行不能再次聚焦或修改新列。
                        if (!mounted ||
                            !widget.enabled ||
                            !widget.options.any((o) => !o.disabled && o.value == option.value)) {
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
                    },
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
