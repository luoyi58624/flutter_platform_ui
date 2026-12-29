import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Picker, PickerOptionState;

import '../../commons/ripple.dart';

/// Material 2 五行多列选择。级联、表单、键盘与虚拟滚动均复用基础 Picker。
class M2Picker<T extends Object> extends Picker<T> {
  const M2Picker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.options,
    super.columns,
    super.columnLabels,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.visibleItemCount,
    super.itemExtent,
    super.style,
    super.labelStyle,
    super.itemStyle,
    super.themeData,
  });

  /// 在共享主题后合并本实例的标题/选项配置。
  @override
  Style buildLabelStyle(BuildContext context) =>
      Style(color: Div.of(context).currentColor.withValues(alpha: .60)).merge(super.buildLabelStyle(context));

  @override
  Style buildOptionStyle(BuildContext context, PickerOptionState<T> option) {
    final vars = Div.of(context);
    final ink = option.selected ? vars.primary : vars.currentColor;
    return Style(
      color: ink,
      iconColor: option.selected ? ink : ink.withValues(alpha: .60),
      bgColor: option.selected ? ink.withValues(alpha: option.focused ? .16 : .08) : null,

      onDisabled: .new(
        color: vars.currentColor.withValues(alpha: .38),
        iconColor: vars.currentColor.withValues(alpha: .38),
        opacity: 1,
        cursor: SystemMouseCursors.forbidden,
      ),
    ).merge(super.buildOptionStyle(context, option));
  }

  @override
  Widget decorateOption(BuildContext context, PickerOptionState<T> option, Div row) => row.withRipple();
}
