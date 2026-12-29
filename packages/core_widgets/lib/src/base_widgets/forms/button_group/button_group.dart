import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show FlexParentData, RenderFlex;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../basic/button.dart' show Button, ButtonThemeData;
import '../checkbox/index.dart';
import '../radio/index.dart';

part 'body.dart';

/// 按钮组的激活方式；单/多选模型分别复用 RadioGroup、CheckboxGroup。
enum ButtonGroupSelection { none, single, multiple }

/// 稳定业务值标识的一项。各项 value 必须唯一，重排时焦点和子树按值保留。
@immutable
class const ButtonGroupItem<T>({
  /// 组内唯一的业务值，重排时用来保持元素和焦点身份。
  required final T value,

  /// 文字、图标或自定义内容。
  required final Object child,

  /// 禁用本项，不取消现有选择。
  final bool disabled = false,

  /// 纯图标项的读屏名称。
  final String? semanticLabel,

  /// 激活命令，先更新选择模型，再调用此回调。
  final VoidCallback? onPressed,

  /// 本项样式，优先于共享及品牌行样式。
  final Style? style,
});

/// 行的外观配置；交互与语义由基础组建立。
typedef ButtonGroupItemStyleBuilder<T> = Style? Function(BuildContext context, ButtonGroupItemState<T> item);

/// 装饰已经配置交互的行，不得另建激活或焦点边界。
typedef ButtonGroupItemBuilder<T> = Widget Function(BuildContext context, ButtonGroupItemState<T> item, Div row);

/// 无品牌外观的连续按钮组。方向键循环移焦、Home/End 到首尾，跳过禁用项。
/// 单选使用手动激活：移焦不改值，Enter/空格/读屏/点击使用同一个激活入口。
/// 与 [Button] 共用 [Tokens.button]。圆角作用于整组，尺寸和排版作用于每一项。
class ButtonGroup<T> extends StatelessWidget {
  /// 普通命令组，不建立选择模型。
  const ButtonGroup({
    super.key,
    required this.items,
    this.axis = .horizontal,
    this.block = false,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.semantics,
    this.resolveButtonTheme = ButtonThemeData.maybeOf,
    this.itemStyle,
    this.itemStyleBuilder,
    this.itemBuilder,
  }) : selection = .none,
       value = null,
       modelValue = null,
       onChanged = null,
       values = null,
       modelValues = null,
       onValuesChanged = null,
       required = true,
       min = null,
       max = null;

  /// 单选值沿用基础 ModelValue 契约；不传自身值时接入外层表单。
  const ButtonGroup.single({
    super.key,
    required this.items,
    this.value,
    this.modelValue,
    this.onChanged,
    this.required = true,
    this.axis = .horizontal,
    this.block = false,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.semantics,
    this.resolveButtonTheme = ButtonThemeData.maybeOf,
    this.itemStyle,
    this.itemStyleBuilder,
    this.itemBuilder,
  }) : selection = .single,
       values = null,
       modelValues = null,
       onValuesChanged = null,
       min = null,
       max = null,
       assert(value == null || modelValue == null);

  /// 多选使用 `List<T>`，复用 CheckboxGroup 的上下限与表单绑定，不修改传入集合。
  const ButtonGroup.multi({
    super.key,
    required this.items,
    this.values,
    this.modelValues,
    this.onValuesChanged,
    this.min,
    this.max,
    this.axis = .horizontal,
    this.block = false,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.semantics,
    this.resolveButtonTheme = ButtonThemeData.maybeOf,
    this.itemStyle,
    this.itemStyleBuilder,
    this.itemBuilder,
  }) : selection = .multiple,
       value = null,
       modelValue = null,
       onChanged = null,
       required = true,
       assert(values == null || modelValues == null),
       assert(min == null || min >= 0),
       assert(max == null || max >= 0),
       assert(min == null || max == null || min <= max);

  /// 按展示顺序排列的唯一业务值。
  final List<ButtonGroupItem<T>> items;

  /// 选择模式，由构造函数确定。
  final ButtonGroupSelection selection;

  /// 单选初值，与 modelValue 互斥。
  final T? value;

  /// 单选双向模型。
  final ValueNotifier<T?>? modelValue;

  /// 单选变化通知。
  final ValueChanged<T?>? onChanged;

  /// 多选初值，与 modelValues 互斥。
  final List<T>? values;

  /// 多选双向模型。
  final ValueNotifier<List<T>>? modelValues;

  /// 多选变化通知。
  final ValueChanged<List<T>>? onValuesChanged;

  /// 单选是否允许再次激活当前值时取消选择。
  final bool required;

  /// 多选的用户交互下限和上限。
  final int? min, max;

  /// 排列与键盘导航方向。横向按最高项对齐，竖向按最宽项对齐；横向箭头服从 RTL。
  final Axis axis;

  /// 横向等分可用宽度；纵向各项铺满可用宽度。无界时按内容收缩。
  final bool block;

  /// 禁用整组，不清除原有选择。
  final bool disabled;

  /// 初次挂载时聚焦选中项或首个可用项。
  final bool autofocus;

  /// 分组容器样式。
  final Style? style;

  /// 分组容器语义；默认保留各项独立节点，页签等组合组件可指定容器角色。
  final Semantics? semantics;

  /// 每组只读取一次按钮主题。页签等只复用交互的控件传 null，保留自己的外观。
  final ButtonThemeData? Function(BuildContext context)? resolveButtonTheme;

  /// 每项共享样式，优先于 itemStyleBuilder，低于各项 style。
  final Style? itemStyle;

  /// 品牌行外观，不能替换选择模型。
  final ButtonGroupItemStyleBuilder<T>? itemStyleBuilder;

  /// 品牌行装饰，例如波纹与共享边线。
  final ButtonGroupItemBuilder<T>? itemBuilder;

  /// 品牌容器的默认外观，低于实例 style。此方法不管理任何选择或交互。
  Style? defaultStyle(BuildContext context) => null;

  @override
  Widget build(BuildContext context) => switch (selection) {
    .none => _GroupBody<T>(group: this),
    .single => RadioGroup<T>(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      required: required,
      child: Builder(
        builder: (context) {
          final scope = RadioGroup.of(context);
          return _GroupBody<T>(
            group: this,
            selected: (v) => scope.modelValue == v,
            activate: (v) => scope.modelValue = v,
          );
        },
      ),
    ),
    .multiple => CheckboxGroup<T>(
      value: values,
      modelValue: modelValues,
      onChanged: onValuesChanged,
      min: min,
      max: max,
      child: Builder(
        builder: (context) {
          final scope = CheckboxGroup.of(context);
          return _GroupBody<T>(
            group: this,
            selected: scope.hasElement,
            restricted: (v) => scope.hasElement(v) ? scope.disabledRemove : scope.disabledAdd,
            // 即使 T 本身是集合，按下一个按钮也只切换该项，不能走整组赋值。
            activate: scope.toggleElement,
          );
        },
      ),
    ),
  };
}

/// 单次构建的行状态，供外观层查询相邻项的共用边。越界相邻项视为未选中/禁用。
@immutable
class ButtonGroupItemState<T> {
  const ButtonGroupItemState._(
    this.group,
    this.groupStyle,
    this.buttonTheme,
    this.index,
    this._selected,
    this._disabled,
  );

  /// 组布局与模式。
  final ButtonGroup<T> group;

  /// 整组合并默认值和实例覆盖后的样式，已解析主题和断点，供首尾项对齐外框。
  final Style? groupStyle;

  /// 本次构建中各项和装饰共享的按钮主题。
  final ButtonThemeData? buttonTheme;

  /// 本项在当前顺序中的位置。
  final int index;
  final bool Function(T) _selected, _disabled;

  /// 本项数据。
  ButtonGroupItem<T> get item => group.items[index];

  /// 本项是否选中。
  bool get selected => isSelected(index);

  /// 本项是否被整组、数据或数量限制禁用。
  bool get disabled => isDisabled(index);

  /// 查询相邻项是否选中。
  bool isSelected(int index) => index >= 0 && index < group.items.length && _selected(group.items[index].value);

  /// 查询相邻项是否禁用。
  bool isDisabled(int index) => index < 0 || index >= group.items.length || _disabled(group.items[index].value);
}
