import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show EventConfig;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/foundation.dart' show internal;

import '../../app/index.dart' show Components, Tokens;
import '../form/index.dart' show FormModelValueMixin;

part 'group.dart';
part 'state.dart';

/// 构建复选标记。checked 为 null 表示半选。
typedef CheckboxBuilder = Widget Function(BuildContext context, bool? checked);

/// 复选框。组内使用 [Checkbox] 和 [Checkbox.indeterminate]，独立使用 [Checkbox.toggle]。
/// 对应的 [Checkbox.raw]、[Checkbox.rawIndeterminate] 和 [Checkbox.rawToggle] 只提供交互和语义。
class Checkbox<T> extends ModelValue<bool> {
  /// [value] 是组选项的业务值，和 [label] 无关。增删由 [CheckboxGroup] 统一通知。
  const Checkbox({
    super.key,
    required T value,
    this.label,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.builder,
  }) : assert(value != null),
       _option = value,
       _values = null,
       indeterminate = false,
       _raw = false,
       _table = false,
       super(value: false);

  /// 自绘组选项。[value] 是业务值，选中状态和数量限制由 [CheckboxGroup] 决定。
  ///
  /// [builder] 在交互节点内构建标记，可通过 [Div.of] 读取选中、禁用和焦点状态。
  /// 可选的 [label] 紧随标记，二者共用热区。不读取 [Tokens.checkbox]，不添加平台反馈。
  const Checkbox.raw({
    super.key,
    required T value,
    required CheckboxBuilder this.builder,
    this.label,
    this.disabled = false,
    this.focusNode,
    this.style,
  }) : assert(value != null),
       _option = value,
       _values = null,
       indeterminate = false,
       _raw = true,
       _table = false,
       super(value: false);

  /// 传入整组可选业务值。未选或半选时点击全选，已全选时点击清空。
  /// 全选项本身不占一个名额，不能与 [CheckboxGroup.max] 同时使用。
  const Checkbox.indeterminate(
    Iterable<T> values, {
    super.key,
    this.label,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.builder,
  }) : _option = null,
       _values = values,
       indeterminate = false,
       _raw = false,
       _table = false,
       super(value: false);

  /// 自绘全选项。与 [Checkbox.indeterminate] 一样按整组业务值计算三态，半选时 [builder] 收到 null。
  /// 不添加平台外观或反馈，与 [Checkbox.raw] 使用相同的标签布局。
  const Checkbox.rawIndeterminate(
    Iterable<T> values, {
    super.key,
    required CheckboxBuilder this.builder,
    this.label,
    this.disabled = false,
    this.focusNode,
    this.style,
  }) : _option = null,
       _values = values,
       indeterminate = false,
       _raw = true,
       _table = false,
       super(value: false);

  /// 独立布尔值，不读取祖先分组。未指定值时可由 FormItem 接管。
  const Checkbox.toggle({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.label,
    this.disabled = false,
    this.indeterminate = false,
    this.focusNode,
    this.style,
    this.builder,
  }) : _option = null,
       _values = null,
       _raw = false,
       _table = false;

  /// 自绘独立复选框。沿用 [Checkbox.toggle] 的布尔值绑定、表单接管和手动半选。
  /// 不添加平台外观或反馈，与 [Checkbox.raw] 使用相同的标签布局。
  const Checkbox.rawToggle({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required CheckboxBuilder this.builder,
    this.label,
    this.disabled = false,
    this.indeterminate = false,
    this.focusNode,
    this.style,
  }) : _option = null,
       _values = null,
       _raw = true,
       _table = false;

  /// 只供表格内部的受控选择列使用。表格决定是否接受操作，标签仅供读屏，支持 Enter 和空格。
  @internal
  const Checkbox.table({
    super.key,
    required bool super.value,
    required String? this.label,
    required this.indeterminate,
    required this.disabled,
    required this.style,
    this.builder,
    super.onChanged,
  }) : _option = null,
       _values = null,
       _raw = false,
       _table = true,
       focusNode = null;

  // 分组业务值不参与独立复选框的布尔绑定。
  final T? _option;
  final Iterable<T>? _values;
  final bool _raw;
  final bool _table;

  /// 禁止交互和聚焦。
  final bool disabled;

  /// 独立控件由外部指定半选，例如表格表头。点击半选项总是请求选中。
  final bool indeterminate;

  /// 普通选项与标记共用热区的文字或组件，表格中仅作读屏名称。
  final Object? label;

  /// 交互区域样式。
  final Style? style;

  /// 由调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 普通构造只替换平台标记，Raw 构造直接使用返回的组件。半选时收到 null。
  final CheckboxBuilder? builder;

  @override
  // ignore: no_logic_in_create_state
  CheckboxState<T> createState() => Components.instance.createCheckboxState<T>();
}
