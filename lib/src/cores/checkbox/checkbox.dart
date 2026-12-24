import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../../widgets/model_value.dart' show ModelValue;
import '../base/toggle.dart';
import '../div/index.dart';

/// 构建复选标记。checked 为 null 表示半选，可通过 [Div.of] 读取交互状态。
typedef CheckboxBuilder = Widget Function(BuildContext context, bool? checked);

/// 独立的布尔复选框，不自动绑定分组或表单。
class const Checkbox({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 禁止交互和聚焦，不改变选中状态。
  final bool disabled = false,

  /// 由调用方控制半选外观，不改变布尔值。激活半选项表示确认选中。
  final bool indeterminate = false,

  /// 交互区域的样式，支持 [Style.onSelected] 等状态变体。
  final Style? style,

  /// 由调用方管理的焦点节点。
  final FocusNode? focusNode,

  /// 装饰已配置交互和语义的视图，必须保留传入视图的点击与键盘逻辑。
  final Widget Function(Div item)? itemBuilder,

  /// 优先于组件预设的 checkboxBuilder。两者均未提供时只绘制 [style]。
  final CheckboxBuilder? builder,
}) extends ModelValue<bool> {
  @override
  State<Checkbox> createState() => _CheckboxState();
}

class _CheckboxState extends ToggleState<Checkbox> {
  @override
  void toggle() {
    // 底层值已是 true 时仍需通知调用方解除半选。
    if (widget.indeterminate && value) {
      notifyChanged(true);
    } else {
      setValue(!value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final checked = widget.indeterminate ? null : value;
    final builder = widget.builder ?? ComponentProvider.of(context).checkboxBuilder;
    final item = buildToggle(
      focusNode: widget.focusNode,
      style: widget.style,
      disabled: widget.disabled,
      semantics: Semantics(
        mergeDescendants: true,
        properties: SemanticsProperties(
          enabled: !widget.disabled,
          checked: checked ?? false,
          mixed: widget.indeterminate,
          onTap: widget.disabled ? null : toggle,
        ),
      ),
      builder: builder == null ? null : (context) => builder(context, checked),
    );
    return widget.itemBuilder?.call(item) ?? item;
  }
}
