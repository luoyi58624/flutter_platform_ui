import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin, ModelValueType;
import 'package:equatable/equatable.dart' show Equatable;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show FlexParentData, PaintingContext, RenderFlex;

import '../../app/index.dart' show Components, Tokens;
import '../../forms/form/index.dart' show FormModelValueMixin;
import '../button/button.dart' show Button, ButtonThemeData;

part 'state.dart';

/// 按钮组选项。省略业务值时按下标标识，未指定禁用时可交互。
class const Option({
  /// 文字或自定义内容。
  final Object? label,

  /// 组内唯一的业务值。
  final Object? value,

  /// 单项禁用不影响其他选项，整组禁用优先。
  final bool disabled = false,
}) with Equatable {
  @override
  bool? get stringify => true;

  @override
  List<Object?> get props => [label, value, disabled];
}

/// 连续排列的按钮。泛型 D 是整组的绑定值类型，不是单个选项的类型。
///
/// 普通组每次激活都回调；单选可用 `ButtonGroup<int?>.single`；
/// 多选用 `ButtonGroup<List<int>>.multi` 或 `ButtonGroup<Set<int>>.multi`。
class ButtonGroup<D> extends ModelValue<D> {
  /// 命令组。每次点击都通知 [onChanged]，不保存选中状态。
  const ButtonGroup({
    super.key,
    super.onChanged,
    required this.children,
    this.axis = .horizontal,
    this.block = false,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.itemStyle,
    this.itemStyleBuilder,
  }) : itemBuilder = null,
       mode = null,
       mandatory = false,
       min = null,
       max = null;

  /// 单选组。仅当 D 可空且 [mandatory] 为 false 时，重复激活可以取消选择。
  const ButtonGroup.single({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required this.children,
    this.mandatory = false,
    this.axis = .horizontal,
    this.block = false,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.itemStyle,
    this.itemStyleBuilder,
    this.itemBuilder,
  }) : mode = .single,
       min = null,
       max = null;

  /// 多选组。从 [value]、[modelValue] 或表单取得 List 或 Set，按不同选项计数，交互时以原集合类型回写。
  const ButtonGroup.multi({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required this.children,
    this.min,
    this.max,
    this.axis = .horizontal,
    this.block = false,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.itemStyle,
    this.itemStyleBuilder,
  }) : itemBuilder = null,
       mandatory = false,
       mode = .multi,
       assert(min == null || min >= 0),
       assert(max == null || max >= 0),
       assert(min == null || max == null || min <= max);

  /// 使用 [Option.label] 展示内容，未提供 [Option.value] 时使用索引。组内标识必须唯一。
  final List<Option> children;

  /// null 表示命令组，其余模式使用 [ModelValue] 绑定选中值。
  final ModelValueType? mode;

  /// 单选禁止再次点击取消。多选的最小选择数使用 [min]。
  final bool mandatory;

  /// 多选的用户交互下限和上限。
  final int? min, max;

  /// 排列和键盘导航方向，横向箭头服从 RTL。
  final Axis axis;

  /// 横向等分可用宽度，纵向各项铺满可用宽度。无界时按内容收缩。
  final bool block;

  /// 禁用整组，不清除已有选择。
  final bool disabled;

  /// 挂载时聚焦已选项或首个可用项。
  final bool autofocus;

  /// 分组外框样式。
  final Style? style;

  /// 各项的共享样式。
  final Style? itemStyle;

  /// 按索引自定义一项的完整样式。返回 null 时使用共享样式。
  final Style? Function(BuildContext context, int index)? itemStyleBuilder;

  /// 单选页签和导航通过此槽复用焦点和激活，接管整行外观，不再套用平台按钮装饰。
  final Widget Function(BuildContext context, int index, Div button)? itemBuilder;

  @override
  // ignore: no_logic_in_create_state
  ButtonGroupState<D> createState() => Components.instance.createButtonGroupState<D>();
}
