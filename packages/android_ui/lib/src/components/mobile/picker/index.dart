import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Picker, PickerOptionState;

import '../../../commons/ripple/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 五行多列选择。级联、表单、键盘与虚拟滚动均复用基础 Picker。
class AndroidPicker<T extends Object> extends Picker<T> {
  const AndroidPicker({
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
      Style(color: context.useM3 ? Div.of(context).iconColor : Div.of(context).currentColor.withValues(alpha: .60))
          .merge(super.buildLabelStyle(context));

  @override
  Style buildOptionStyle(BuildContext context, PickerOptionState<T> option) =>
      (context.useM3 ? _m3Option(context, option) : _m2Option(context, option)).merge(
        super.buildOptionStyle(context, option),
      );

  @override
  Widget decorateOption(BuildContext context, PickerOptionState<T> option, Div row) => row.withRipple();
}
