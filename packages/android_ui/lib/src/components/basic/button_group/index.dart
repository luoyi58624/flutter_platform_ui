import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart'
    show ButtonGroup, ButtonGroupItemBuilder, ButtonGroupItemState, ButtonGroupItemStyleBuilder;

import '../../../commons/ripple.dart';
import '../button/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 连续按钮组。模型、数量限制、键盘和焦点完全复用基础组。
///
/// 与 [AndroidButton] 共享 [Tokens.button]，通过 [style] 和 [itemStyle] 局部覆盖。
class AndroidButtonGroup<T> extends ButtonGroup<T> {
  /// 普通命令组，onPressed 定义各项动作。
  const AndroidButtonGroup({
    super.key,
    required super.items,
    super.axis,
    super.block,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
  });

  /// 单选组，支持基础表单接管及再次点击取消选择。
  const AndroidButtonGroup.single({
    super.key,
    required super.items,
    super.value,
    super.modelValue,
    super.onChanged,
    super.required,
    super.axis,
    super.block,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
  }) : super.single();

  /// 多选组，支持空列表初值、数量限制和表单重置。
  const AndroidButtonGroup.multi({
    super.key,
    required super.items,
    super.values,
    super.modelValues,
    super.onValuesChanged,
    super.min,
    super.max,
    super.axis,
    super.block,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
  }) : super.multi();

  @override
  ButtonGroupItemStyleBuilder<T> get itemStyleBuilder => _style;

  @override
  ButtonGroupItemBuilder<T> get itemBuilder => _decorate;
}
