import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Checkbox, CheckboxBuilder, CheckboxGroup;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/ripple.dart';
import '../../theme.dart';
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

  /// 独立布尔模式，用于全选或表单外的布尔选项，不参与所在多选组。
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

  /// 分组业务值，缺省使用 label；布尔模式下为初始值，受控时为当前值。
  final T? value;

  /// 独立布尔模式的双向模型，由创建者释放。
  final ValueNotifier<T>? modelValue;

  /// 只报告切换请求，选中状态始终以外部传入的 [value] 为准。
  final bool controlled;

  /// 独立于可见文字的读屏名称，适用于图标形式的复选框。
  final String? semanticLabel;

  /// 传递给基础复选框的交互配置，不另加点击区域。
  final Event? event;

  /// 布尔模式报告目标值；组内模式在选中时报告业务值。
  final ValueChanged<T>? onChanged;

  /// 与标记共用热区的文字、图标或组件。
  final Object? label;

  /// 禁用本项；分组的 min/max 还可进一步限制交互。
  final bool disabled;

  /// 半选只改变外观与语义，激活时总是确认选中。
  final bool indeterminate;

  /// 替换半选标记，不替换状态机。
  final Object? indeterminateIcon;

  /// 可自定义三态标记，不替换点击、键盘、读屏或标记周围的波纹。
  final CheckboxBuilder? markerBuilder;

  /// 方形标记尺寸；默认热区至少为 48，紧凑布局可通过 [style] 调整。
  final double size;

  /// 根样式，优先于祖先以 [M2Checkbox] 为键提供的 Style。
  final Style? style;

  /// 标签局部样式。
  final Style? labelStyle;

  /// 外部焦点节点。
  final FocusNode? focusNode;

  /// 是否独立于分组。
  final bool isToggle;

  @override
  Widget build(BuildContext context) {
    final marker = useMemoized(GlobalKey.new);
    return M2Theme.withDefaults(context, (context) {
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
        style: ChoiceContent.surface(context, disabled: inactive, theme: theme.getVar<Style>(M2Checkbox), style: style),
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
    });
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
