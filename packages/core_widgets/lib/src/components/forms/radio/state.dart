part of 'radio.dart';

/// 单选框的交互状态。平台只负责绘制内容与反馈。
abstract class RadioState<T> extends ToggleState<Radio<T>, bool> with FormModelValueMixin<Radio<T>, bool> {
  /// 独立布尔值不订阅祖先分组。
  RadioGroupScope? get group => widget._option == null ? null : RadioGroup.of(context, option: widget._option);
  bool get disabled => widget.disabled;

  @override
  bool get defaultValue => false;

  @override
  bool get checked => widget._option == null ? value : group!.modelValue == widget._option;

  @override
  void toggle() {
    if (!mounted || disabled) return;
    if (widget._option == null) return setValue(widget.toggleable ? !value : true);
    group!.modelValue = widget._option;
  }

  @override
  Style buildDefaultStyle() => StyleContext(context).getStyle(Tokens.radio) ?? const .new();

  /// 标记和标签绘制在同一交互节点内。
  Widget buildContent(BuildContext context);

  @override
  Widget build(BuildContext context) => buildToggle(
    style: widget.style,
    focusNode: widget.focusNode,
    disabled: disabled,
    builder: buildContent,
    semantics: .new(
      mergeDescendants: true,
      properties: .new(
        enabled: !disabled,
        onTap: disabled ? null : toggle,
        checked: widget._option == null ? null : checked,
        toggled: widget._option == null ? checked : null,
        inMutuallyExclusiveGroup: widget._option != null,
      ),
    ),
  );
}
