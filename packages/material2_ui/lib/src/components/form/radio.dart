import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Radio, RadioGroup;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/ripple.dart';
import '../../theme.dart';
import 'choice_content.dart';

/// Material 2 单选项。放在 [RadioGroup] 内时以 [value]（缺省为 [label]）作为业务值。
/// 分组、表单绑定与是否允许取消由基础 [RadioGroup] 负责。
class M2Radio<T> extends HookWidget {
  const M2Radio({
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

  /// 独立布尔控件，不读取分组。使用 `M2Radio<bool>.toggle`，未传值时从 false 开始。
  const M2Radio.toggle({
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

  /// 分组业务值；独立布尔模式下是初始选中值。
  final T? value;

  /// 独立布尔模式的双向模型，由调用方释放。
  final ValueNotifier<T>? modelValue;

  /// 用户选择后的通知，分组的整体变更仍通过 RadioGroup.onChanged 接收。
  final ValueChanged<T>? onChanged;

  /// 文字、图标或自定义内容，与标记共用点击和读屏区域。
  final Object? label;

  /// 禁止点击和键盘操作，保留外部选中状态。
  final bool disabled;

  /// 标记直径；触控区域至少为 48。
  final double size;

  /// 控件根样式，优先于祖先以 [M2Radio] 为键提供的 Style。
  final Style? style;

  /// 标签的局部样式。
  final Style? labelStyle;

  /// 调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 是否为不参与分组的布尔模式。
  final bool isToggle;

  @override
  Widget build(BuildContext context) {
    final marker = useMemoized(GlobalKey.new);
    return M2Theme.withDefaults(context, (context) {
      final theme = Div.of(context);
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
        style: ChoiceContent.surface(context, disabled: disabled, theme: theme.getVar<Style>(M2Radio), style: style),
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
        itemBuilder: (item) =>
            item.withRipple(indicator: marker, color: theme.secondary, opacity: .12, hoverOpacity: .08),
        builder: (context) => _content(context, marker),
      );
    });
  }

  /// 标记跟随基础控件的状态；文字点击时波纹中心仍锚定这里。
  Widget _content(BuildContext context, GlobalKey marker) {
    final checked = Div.of(context).isSelected;
    return ChoiceContent.build(
      context,
      marker: marker,
      diameter: 40 + (size - 20).clamp(0.0, double.infinity),
      glyph: checked ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      iconSize: size * 24 / 20,
      checked: checked,
      disabled: disabled,
      label: label,
      labelStyle: labelStyle,
    );
  }
}
