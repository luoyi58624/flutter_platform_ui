import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../form/index.dart' show FormModelValueMixin;

part 'column.dart';

/// [Tokens.picker]：多列滚轮的标题与选项外观。
@immutable
class const PickerThemeData({
  /// 列标题。
  final Style? labelStyle,

  /// 每项的内容和状态。
  final Style? itemStyle,
}) implements ElMergeModel<PickerThemeData> {
  @override
  PickerThemeData merge(PickerThemeData? other) => other == null
      ? this
      : .new(
          labelStyle: labelStyle?.merge(other.labelStyle) ?? other.labelStyle,
          itemStyle: itemStyle?.merge(other.itemStyle) ?? other.itemStyle,
        );
}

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
    this.themeData,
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

  /// 标题和选项的局部配置。实例的 [labelStyle] 和 [itemStyle] 优先。
  final PickerThemeData? themeData;

  PickerThemeData? _theme(BuildContext context) =>
      StyleContext(context).getVar<PickerThemeData>(Tokens.picker)?.merge(themeData) ?? themeData;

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

  /// 标题的实例样式整份替换主题或默认外观。
  Style buildLabelStyle(BuildContext context) {
    if (labelStyle case final style?) return style;
    final label = _theme(context)?.labelStyle;
    return label?.copyWith(minHeight: label.minHeight ?? 32, alignment: label.alignment ?? Alignment.center) ??
        const .new(minHeight: 32, alignment: .center, fontSize: 13, fontWeight: .w500);
  }

  /// 裸用时区分选中、键盘焦点与禁用；品牌自绘行只复用滚轮布局。
  Style buildOptionStyle(BuildContext context, PickerOptionState<T> option) {
    if (itemStyle case final style?) return style;
    final item = _theme(context)?.itemStyle;
    if (item != null) {
      return item.copyWith(
        alignment: item.alignment ?? Alignment.center,
        userSelect: item.userSelect ?? UserSelect.none,
        textOverflow: item.textOverflow ?? TextOverflow.ellipsis,
        maxLines: item.maxLines ?? 1,
      );
    }
    return .new(
      alignment: .center,
      userSelect: .none,
      textOverflow: .ellipsis,
      maxLines: 1,
      borderRadius: .circular(6),
      onSelected: const .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd), fontWeight: .w600),
      onDisabled: const .new(opacity: .45),
      outline: option.focused ? const .new(outlineColor: .new(0xff2861dd), outlineWidth: 2, outlineOffset: -2) : null,
    );
  }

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

  PickerResolution<T>? _snapshot;

  /// 当前有效路径；原始 value 可保留无效/禁用的外部值，解析不隐式触发回写。
  /// 同一份输入只建立一次不可变快照，键盘、点击和渲染共用。
  PickerResolution<T> get resolved => _snapshot ??= widget.resolve(value);

  @override
  void didChangeValue(List<T> previous) {
    _snapshot = null;
    super.didChangeValue(previous);
  }

  @override
  void didUpdateWidget(covariant Picker<T> oldWidget) {
    _snapshot = null;
    super.didUpdateWidget(oldWidget);
  }

  /// 聚焦指定可用列。每列只有一个键盘遍历入口，不因虚拟行回收而丢失焦点。
  void focusColumn(int column) {
    final node = _focus[column];
    if (node != null) FocusUtil.requestFocus(node);
  }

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
    // 独立列的其他候选和选择不变，无需再解析整套模型。
    final selected = widget.columns != null
        ? List<T>.unmodifiable(List<T>.of(current.selected)..[column] = next)
        : widget.resolve(<T>[...current.selected.take(column), next]).selected;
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
                path: data.selected,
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
