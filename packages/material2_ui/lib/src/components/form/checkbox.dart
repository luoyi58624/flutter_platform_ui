import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Checkbox, CheckboxBuilder, CheckboxGroup;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/ripple.dart';
import 'choice_content.dart';

/// Material 2 复选项，自动使用最近的 [CheckboxGroup] 业务值和数量限制。
class M2Checkbox<T> extends HookWidget {
  const M2Checkbox({
    super.key,
    this.value,
    this.label,
    this.onChanged,
    this.disabled = false,
    this.indeterminate = false,
    this.indeterminateIcon,
    this.markerBuilder,
    this.size = 18,
    this.style,
    this.labelStyle,
    this.focusNode,
    this.semanticLabel,
    this.event,
  }) : assert(value != null || label is T),
       assert(size > 0 && size < double.infinity),
       isToggle = false,
       controlled = false,
       modelValue = null;

  final T? value;
  final Object? label;

  /// 组内选中时报告业务值，独立模式报告布尔值。
  final ValueChanged<T>? onChanged;
  final bool disabled;
  final bool indeterminate;
  final Object? indeterminateIcon;

  /// 只替换三态标记，不接管点击、键盘或波纹。
  final CheckboxBuilder? markerBuilder;
  final double size;
  final Style? style;
  final Style? labelStyle;
  final FocusNode? focusNode;
  final String? semanticLabel;
  final Event? event;

  /// 独立布尔控件，不参与祖先分组。受控模式由调用者回传 [value]。
  const M2Checkbox.toggle({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    this.label,
    this.disabled = false,
    this.indeterminate = false,
    this.indeterminateIcon,
    this.markerBuilder,
    this.size = 18,
    this.style,
    this.labelStyle,
    this.focusNode,
    this.semanticLabel,
    this.event,
    this.controlled = false,
  }) : assert(false is T),
       assert(value == null || modelValue == null),
       assert(!controlled || value != null),
       assert(size > 0 && size < double.infinity),
       isToggle = true;

  final bool isToggle;
  final bool controlled;
  final ValueNotifier<T>? modelValue;

  @override
  Widget build(BuildContext context) {
    final marker = useMemoized(GlobalKey.new);
    final theme = Div.of(context);
    final choice = value ?? label;
    final group = isToggle ? null : CheckboxGroup.maybeOf(context, option: choice);
    final checked = group?.hasElement(choice) ?? false;
    final inactive =
        disabled ||
        (group == null
            ? false
            : checked && !indeterminate
            ? group.disabledRemove
            : !checked && group.disabledAdd);
    return Checkbox(
      grouped: controlled || group != null,
      semanticLabel: semanticLabel,
      event: event,
      value: isToggle
          ? value as bool?
          : group == null
          ? null
          : checked,
      modelValue: modelValue as ValueNotifier<bool>?,
      indeterminate: indeterminate,
      disabled: inactive,
      focusNode: focusNode,
      style: Style(direction: Directionality.maybeOf(context)).merge(style),
      onChanged: (next) {
        if (isToggle) {
          onChanged?.call(next as T);
        } else {
          final selected = group == null ? next : group.toggleElement(choice, indeterminate: indeterminate);
          if (selected == true) onChanged?.call(choice as T);
        }
      },
      itemBuilder: (item) =>
          item.withRipple(indicator: marker, color: theme.secondary, opacity: .12, hoverOpacity: .08),
      builder: (context, checked) => _content(context, marker, checked, inactive),
    );
  }

  /// 半选可替换图标；无论点哪里，波纹都以标记为中心。
  Widget _content(BuildContext context, GlobalKey marker, bool? checked, bool inactive) {
    final glyph = switch (checked) {
      null => indeterminateIcon ?? Icons.indeterminate_check_box,
      true => Icons.check_box,
      false => Icons.check_box_outline_blank,
    };
    return ChoiceContent.build(
      context,
      marker: marker,
      diameter: 40 + (size - 18).clamp(0.0, double.infinity),
      glyph: markerBuilder?.call(context, checked) ?? glyph,
      iconSize: checked == null && indeterminateIcon != null ? size : size * 24 / 18,
      checked: checked != false,
      disabled: inactive,
      label: label,
      labelStyle: labelStyle,
    );
  }
}
