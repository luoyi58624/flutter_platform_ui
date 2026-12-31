import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Radio, RadioGroup;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';
import '../choice_content.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 单选项。放在 [RadioGroup] 内时以 [value]（缺省为 [label]）作为业务值。
/// 分组、表单绑定与是否允许取消由基础 [RadioGroup] 负责。
class AndroidRadio<T> extends HookWidget {
  const AndroidRadio({
    super.key,
    this.value,
    this.label,
    this.onChanged,
    this.disabled = false,
    this.size = 20,
    this.style,
    this.labelStyle,
    this.focusNode,
  }) : assert(value != null || label is T),
       assert(size > 0 && size < double.infinity),
       isToggle = false,
       modelValue = null;

  final T? value;
  final Object? label;
  final ValueChanged<T>? onChanged;
  final bool disabled;
  final double size;
  final Style? style;
  final Style? labelStyle;
  final FocusNode? focusNode;

  /// 独立布尔控件，不读取分组。未传值时从 false 开始。
  const AndroidRadio.toggle({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    this.label,
    this.disabled = false,
    this.size = 20,
    this.style,
    this.labelStyle,
    this.focusNode,
  }) : assert(false is T),
       assert(value == null || modelValue == null),
       assert(size > 0 && size < double.infinity),
       isToggle = true;

  /// 独立模式的双向模型。
  final ValueNotifier<T>? modelValue;
  final bool isToggle;

  @override
  Widget build(BuildContext context) {
    final marker = useMemoized(GlobalKey.new);
    final theme = Div.of(context);
    final m3 = context.useM3;
    final local = style ?? theme.getStyle(Tokens.radio) ?? const Style();
    final choice = value ?? label;
    final group = isToggle ? null : RadioGroup.maybeOf(context, option: choice);
    return Radio(
      grouped: group != null,
      value: isToggle
          ? value as bool?
          : group == null
          ? null
          : group.modelValue == choice,
      modelValue: modelValue as ValueNotifier<bool>?,
      toggleable: isToggle || group?.widget.required != true,
      disabled: disabled,
      focusNode: focusNode,
      style: local.copyWith(direction: local.direction ?? Directionality.maybeOf(context)),
      onChanged: (checked) {
        if (isToggle) {
          onChanged?.call(checked as T);
        } else if (group == null) {
          if (checked) onChanged?.call(choice as T);
        } else {
          final selecting = group.modelValue != choice;
          group.modelValue = choice;
          if (selecting) onChanged?.call(choice as T);
        }
      },
      itemBuilder: (item) => item.withRipple(
        indicator: marker,
        color: m3 ? theme.primary : theme.secondary,
        opacity: m3 ? null : .12,
        hoverOpacity: .08,
      ),
      builder: (context) => _content(context, marker),
    );
  }
}

extension<T> on AndroidRadio<T> {
  /// 标记跟随基础控件的状态；文字点击时波纹中心仍锚定这里。
  Widget _content(BuildContext context, GlobalKey marker) {
    final vars = Div.of(context);
    final checked = vars.isSelected;
    return ChoiceContent.build(
      context,
      marker: marker,
      diameter: 40 + (size - 20).clamp(0.0, double.infinity),
      glyph: context.useM3 ? _m3Ring(vars, checked) : _m2Ring(checked),
      iconSize: size * 24 / 20,
      checked: checked,
      disabled: disabled,
      label: label,
      labelStyle: labelStyle,
    );
  }
}
