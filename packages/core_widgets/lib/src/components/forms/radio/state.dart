part of 'radio.dart';

/// 组内比较业务值，独立时读写自身的布尔值。
abstract class RadioState<T> extends ToggleState<Radio<T>, bool> with FormModelValueMixin<Radio<T>, bool> {
  RadioGroupScope? _group;

  /// 本次构建从祖先读取的 [Tokens.radio]，平台绘制圆点时直接使用。
  RadioThemeData get themeData => _themeData;
  late RadioThemeData _themeData;

  @override
  bool get defaultValue => false;

  /// 分组选项不复制组内的选中态。
  @override
  bool get checked => _group == null ? value : _group!.modelValue == widget._option;

  /// 点击、空格、读屏和方向键共用同一条写入路径。
  @override
  void toggle() {
    if (!mounted || widget.disabled) return;
    if (_group == null) return setValue(widget.toggleable ? !value : true);
    _group!.modelValue = widget._option;
  }

  /// 平台补充默认反馈，实例样式由 [buildToggle] 最后合并。
  @override
  @mustCallSuper
  Style buildDefaultStyle() => themeData.style ?? const .new();

  /// 平台只绘制单选圆点，不处理标签和点击。
  @protected
  Widget buildRadio(BuildContext context);

  @override
  Widget build(BuildContext context) {
    _group = widget._option == null ? null : RadioGroup.of(context, option: widget._option);
    final theme = StyleContext(context).getVar<RadioThemeData>(Tokens.radio);
    assert(theme?.size != null && theme?.spacing != null, '请在 Tokens.radio 中配置 size 和 spacing。');
    _themeData = theme!;
    final radio = widget.builder ?? buildRadio;
    final label = widget.label == null ? null : Flexible(child: Div(child: widget.label));
    return buildToggle(
      style: widget.style,
      focusNode: widget.focusNode,
      disabled: widget.disabled,
      semantics: .new(
        mergeDescendants: true,
        properties: .new(
          enabled: !widget.disabled,
          onTap: widget.disabled ? null : toggle,
          checked: _group == null ? null : checked,
          toggled: _group == null ? checked : null,
          inMutuallyExclusiveGroup: _group != null,
        ),
      ),
      builder: label == null
          ? radio
          : (context) => Row(mainAxisSize: .min, spacing: themeData.spacing!, children: [radio(context), label]),
    );
  }
}
