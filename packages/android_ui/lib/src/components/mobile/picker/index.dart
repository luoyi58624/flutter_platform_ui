import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PickerState, PickerOptionState;

import '../../../commons/ripple/index.dart';

/// Material 五行多列选择。级联、表单、键盘与虚拟滚动均复用基础 Picker。
class AndroidPickerState<T extends Object> extends PickerState<T> {
  @override
  Style buildLabelStyle(BuildContext context) {
    final vars = Div.of(context);
    return Style(color: context.useM3 ? vars.iconColor : vars.currentColor.withValues(alpha: .60))
        .merge(super.buildLabelStyle(context));
  }

  @override
  Style buildOptionStyle(BuildContext context, PickerOptionState<T> option) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final ink = m3 ? vars.textColor : vars.currentColor;
    final muted = ink.withValues(alpha: .38);
    final selected = m3 ? vars.onSecondaryContainer : vars.primary;
    final min = themeData?.itemStyle?.minHeight;
    return Style(
      color: option.selected ? selected : ink,
      iconColor: option.selected
          ? selected
          : m3
          ? vars.iconColor
          : ink.withValues(alpha: .60),
      bgColor: !option.selected
          ? null
          : m3
          ? vars.secondaryContainer
          : selected.withValues(alpha: option.focused ? .16 : .08),
      margin: m3 ? const .symmetric(horizontal: 2) : null,
      borderRadius: m3 ? .circular(min is num && min.isFinite && min > 0 ? min / 2 : 24) : null,
      outline: m3 && option.focused ? .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2) : null,
      onDisabled: .new(color: muted, iconColor: muted, opacity: 1, cursor: SystemMouseCursors.forbidden),
    ).merge(super.buildOptionStyle(context, option));
  }

  @override
  Widget decorateOption(BuildContext context, PickerOptionState<T> option, Div row) => row.withRipple();
}
