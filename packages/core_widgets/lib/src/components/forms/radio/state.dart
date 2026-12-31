part of 'radio.dart';

/// 组内比较业务值，独立时读写自身的布尔值。
abstract class RadioState<T> extends State<Radio<T>>
    with ModelValueMixin<Radio<T>, bool>, FormModelValueMixin<Radio<T>, bool> {
  static const _keyboard = EventConfig(keyboardActivation: .space);
  RadioGroupScope? _group;

  @override
  bool get defaultValue => false;

  /// 分组选项不复制组内的选中态。
  bool get checked => _group == null ? value : _group!.modelValue == widget._option;

  /// 点击、空格、读屏和方向键共用同一条写入路径。
  void _select([TapEventDetails? event]) {
    if (!mounted || widget.disabled || event?.defaultPrevented == true) return;
    if (_group == null) return setValue(widget.toggleable ? !value : true);
    _group!.modelValue = widget._option;
  }

  /// 平台只绘制单选圆点，不处理标签和点击。
  @protected
  Widget buildRadio(BuildContext context);

  /// 单选框的主题样式。
  Style get style => StyleContext(context).getStyle(Tokens.radio) ?? const .new();

  @override
  Widget build(BuildContext context) {
    _group = widget._option == null ? null : RadioGroup.of(context, option: widget._option);
    final radio = Builder(builder: widget.builder ?? buildRadio);
    final label = widget.label == null ? null : Flexible(child: Div(child: widget.label));
    return Div(
      style: style.merge(widget.style),
      focusNode: widget.focusNode,
      selected: checked,
      disabled: widget.disabled,
      event: widget.disabled ? null : .new(config: _keyboard, onTap: _select),
      semantics: .new(
        mergeDescendants: true,
        properties: .new(
          enabled: !widget.disabled,
          onTap: widget.disabled ? null : _select,
          checked: _group == null ? null : checked,
          toggled: _group == null ? checked : null,
          inMutuallyExclusiveGroup: _group != null,
        ),
      ),
      child: label == null ? radio : Row(mainAxisSize: .min, spacing: 8, children: [radio, label]),
    );
  }
}
