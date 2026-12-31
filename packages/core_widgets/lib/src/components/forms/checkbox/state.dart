part of 'checkbox.dart';

/// 复选框的分组订阅、独立值和键盘操作。平台只需绘制内容与反馈。
abstract class CheckboxState<T> extends ToggleState<Checkbox<T>, Object?>
    with FormModelValueMixin<Checkbox<T>, Object?> {
  @override
  bool get defaultValue => false;

  /// 独立模式不读取分组；组内直接查询当前选择，不复制一份布尔值。
  CheckboxGroupScope? get group => _group;
  CheckboxGroupScope? _group;

  @override
  bool get checked => group?.hasElement(widget.value) ?? (value == true);

  /// null 表示半选。
  bool? get checkState => widget.indeterminate ? null : checked;

  /// 数量限制只禁用当前不允许的操作。
  bool get disabled =>
      widget.disabled || (group?.isLimited(widget.value, indeterminate: widget.indeterminate) ?? false);

  @override
  Event get toggleEvent {
    final base = super.toggleEvent;
    final extra = widget.event;
    if (extra == null) return base;
    final merged = base.merge(extra);
    if (extra.onTap == null) return merged;
    return merged.copyWith(
      onTap: (event) {
        extra.onTap!(event);
        base.onTap!(event);
      },
    );
  }

  @override
  void didUpdateWidget(covariant Checkbox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isToggle && (widget.grouped && !oldWidget.grouped || !oldWidget.isToggle) && !formBound) {
      receiveValue(widget.modelValue?.value ?? widget.value ?? false);
    }
  }

  @override
  void toggle() {
    if (disabled) return;
    final owner = group;
    if (owner != null) {
      final selected = owner.toggleElement(widget.value, indeterminate: widget.indeterminate);
      if (selected == true) widget._onSelected?.call(widget.value as T);
    } else if (widget.grouped || (widget.indeterminate && checked)) {
      notifyChanged(checkState != true);
    } else {
      setValue(!checked);
    }
  }

  /// 交互区域沿用当前平台的 Checkbox 样式。
  @override
  @mustCallSuper
  Style buildDefaultStyle() => StyleContext(context).getStyle(Tokens.checkbox) ?? const .new();

  /// 在交互节点内构建标记与标签，平台可按自己的排版实现。
  @protected
  Widget buildContent(BuildContext context);

  @override
  Widget build(BuildContext context) {
    _group = widget.isToggle ? null : CheckboxGroup.of(context, option: widget.value);
    return buildToggle(
      itemBuilder: widget.itemBuilder,
      focusNode: widget.focusNode,
      style: widget.style,
      disabled: disabled,
      semantics: .new(
        container: widget.semanticLabel != null,
        mergeDescendants: true,
        properties: SemanticsProperties(
          label: widget.semanticLabel,
          enabled: !disabled,
          checked: checked && !widget.indeterminate,
          mixed: widget.indeterminate,
          onTap: disabled ? null : toggle,
        ),
      ),
      builder: buildContent,
    );
  }
}
