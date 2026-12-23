import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../../widgets/model_value.dart' show ModelValue, ModelValueMixin;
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

  /// 在交互区域内构建标记，可用 [Div.of] 读取选中、悬停和按压状态。
  /// 未指定时使用组件预设的 radioBuilder，无预设时只绘制 [style]。
  final WidgetBuilder? builder,
}) extends ModelValue<bool> {
  @override
  State<Radio> createState() => _RadioState();
}

class _RadioState extends State<Radio> with ModelValueMixin<Radio, bool> {
  @override
  bool get defaultValue => false;

  void _toggle() {
    if (!value || widget.toggleable) setValue(!value);
  }

  late final _event = Event(
    config: const EventConfig(keyboardActivation: .space),
    onTap: (event) {
      if (!event.defaultPrevented) _toggle();
    },
  );

  @override
  Widget build(BuildContext context) {
    final builder = widget.builder ?? ComponentProvider.of(context).radioBuilder;
    return Div(
      style: widget.style,
      selected: value,
      disabled: widget.disabled,
      event: widget.disabled ? null : _event,
      semantics: Semantics(
        mergeDescendants: true,
        enabled: !widget.disabled,
        toggled: value,
        onTap: widget.disabled ? null : _toggle,
      ),
      child: builder == null ? null : Builder(builder: builder),
    );
  }
}
