import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Checkbox, CheckboxBuilder, CheckboxGroup;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';
import '../choice_content.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 复选项，自动使用最近的 [CheckboxGroup] 业务值和数量限制。
class AndroidCheckbox<T> extends HookWidget {
  const AndroidCheckbox({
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
  const AndroidCheckbox.toggle({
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
    final m3 = context.useM3;
    final local = style ?? theme.getStyle(Tokens.checkbox) ?? const Style();
    final choice = value ?? label;
    final group = isToggle ? null : CheckboxGroup.maybeOf(context, option: choice);
    final inactive = disabled || (group?.isLimited(choice, indeterminate: indeterminate) ?? false);
    return Checkbox(
      grouped: controlled || group != null,
      semanticLabel: semanticLabel,
      event: event,
      value: isToggle ? value as bool? : group?.hasElement(choice),
      modelValue: modelValue as ValueNotifier<bool>?,
      indeterminate: indeterminate,
      disabled: inactive,
      focusNode: focusNode,
      style: local.copyWith(direction: local.direction ?? Directionality.maybeOf(context)),
      onChanged: (next) {
        if (isToggle) {
          onChanged?.call(next as T);
        } else {
          final selected = group == null ? next : group.toggleElement(choice, indeterminate: indeterminate);
          if (selected == true) onChanged?.call(choice as T);
        }
      },
      itemBuilder: (item) => item.withRipple(
        indicator: marker,
        color: m3 ? theme.primary : theme.secondary,
        opacity: m3 ? null : .12,
        hoverOpacity: .08,
      ),
      builder: (context, checked) => _content(context, marker, checked, inactive),
    );
  }
}

extension<T> on AndroidCheckbox<T> {
  /// 半选可替换图标；无论点哪里，波纹都以标记为中心。
  Widget _content(BuildContext context, GlobalKey marker, bool? checked, bool inactive) {
    return ChoiceContent.build(
      context,
      marker: marker,
      diameter: 40 + (size - 18).clamp(0.0, double.infinity),
      glyph:
          markerBuilder?.call(context, checked) ??
          (context.useM3 ? _m3Check(context, checked, inactive) : _m2Check(checked)),
      iconSize: checked == null && indeterminateIcon != null ? size : size * 24 / 18,
      checked: checked != false,
      disabled: inactive,
      label: label,
      labelStyle: labelStyle,
    );
  }
}
