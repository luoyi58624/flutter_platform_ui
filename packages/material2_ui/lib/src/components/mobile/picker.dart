import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Picker, PickerOptionState, PickerState;

import '../../commons/ripple.dart';
import '../../theme.dart';

/// 多列选择器的共享标题与选项外观，不包含选择模型。
@immutable
class M2PickerThemeData {
  const M2PickerThemeData({this.labelStyle, this.itemStyle});

  /// 默认 32 最小高度、12 号次要文字。
  final Style? labelStyle;

  /// 默认居中 16 号文字与主色选中反馈。
  final Style? itemStyle;

  /// 局部配置按样式字段合并。
  M2PickerThemeData merge(M2PickerThemeData? other) => other == null
      ? this
      : M2PickerThemeData(
          labelStyle: labelStyle?.merge(other.labelStyle) ?? other.labelStyle,
          itemStyle: itemStyle?.merge(other.itemStyle) ?? other.itemStyle,
        );
}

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
    this.themeData,
  });

  /// 在共享主题后合并本实例的标题/选项配置。
  final M2PickerThemeData? themeData;

  M2PickerThemeData _theme(BuildContext context) =>
      (Div.of(context).getVar<M2PickerThemeData>(M2PickerThemeData) ?? const M2PickerThemeData()).merge(themeData);

  @override
  Style buildLabelStyle(BuildContext context) => Style(
    minHeight: 32,
    alignment: .center,
    color: Div.of(context).currentColor.withValues(alpha: .60),
    fontSize: 12,
  ).merge(_theme(context).labelStyle).merge(labelStyle);

  @override
  Style buildOptionStyle(BuildContext context, PickerOptionState<T> option) {
    final vars = Div.of(context);
    final ink = option.selected ? vars.primary : vars.currentColor;
    return Style(
      userSelect: .none,
      alignment: .center,
      padding: .symmetric(horizontal: 8),
      color: ink,
      iconColor: option.selected ? ink : ink.withValues(alpha: .60),
      bgColor: option.selected ? ink.withValues(alpha: option.focused ? .16 : .08) : null,
      onHover: Style(bgColor: ink.withValues(alpha: option.selected ? .12 : .04)),
      onDisabled: Style(
        color: vars.currentColor.withValues(alpha: .38),
        iconColor: vars.currentColor.withValues(alpha: .38),
        opacity: 1,
        cursor: SystemMouseCursors.forbidden,
      ),
      fontSize: 16,
      lineHeight: 1.5,
      maxLines: 1,
      textOverflow: .ellipsis,
    ).merge(_theme(context).itemStyle).merge(itemStyle);
  }

  @override
  Widget decorateOption(BuildContext context, PickerOptionState<T> option, Div row) => row.withRipple();

  @override
  PickerState<T> createState() => _M2PickerState<T>();
}

class _M2PickerState<T extends Object> extends PickerState<T> {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, super.build);
}
