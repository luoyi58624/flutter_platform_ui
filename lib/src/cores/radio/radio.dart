import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../../widgets/model_value.dart' show ModelValue;
import '../base/toggle.dart';
import '../div/index.dart';

/// 独立的布尔控件，默认未选中。点击或松开空格切换，不自动接入分组或表单。
class const Radio({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 禁止交互和聚焦，不改变选中状态。
  final bool disabled = false,

  /// 是否允许再次点击取消选中。
  final bool toggleable = true,

  /// 作用于交互区域，可通过 [Style.onSelected] 等变体定制外观。
  final Style? style,

  /// 由调用方持有的焦点节点。
  final FocusNode? focusNode,

  /// 装饰已配置交互和语义的视图，例如让波纹只在标记处扩散。
  /// 必须保留传入视图，不要另建点击或键盘状态机。
  final Widget Function(Div item)? itemBuilder,

  /// 在交互区域内构建标记，可用 [Div.of] 读取选中、悬停和按压状态。
  /// 未指定时使用组件预设的 radioBuilder，无预设时只绘制 [style]。
  final WidgetBuilder? builder,
}) extends ModelValue<bool> {
  @override
  State<Radio> createState() => _RadioState();
}

class _RadioState extends ToggleState<Radio> {
  @override
  void toggle() {
    if (!value || widget.toggleable) setValue(!value);
  }

  @override
  Widget build(BuildContext context) {
    final item = buildToggle(
      focusNode: widget.focusNode,
      style: widget.style,
      disabled: widget.disabled,
      semantics: Semantics(
        mergeDescendants: true,
        enabled: !widget.disabled,
        toggled: value,
        onTap: widget.disabled ? null : toggle,
      ),
      builder: widget.builder ?? ComponentProvider.of(context).radioBuilder,
    );
    return widget.itemBuilder?.call(item) ?? item;
  }
}
