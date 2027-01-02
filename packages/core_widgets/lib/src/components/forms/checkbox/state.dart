part of 'checkbox.dart';

/// 复选框的分组订阅、独立值和键盘操作。平台只需绘制内容与反馈。
abstract class CheckboxState<T> extends State<Checkbox<T>>
    with ModelValueMixin<Checkbox<T>, bool>, FormModelValueMixin<Checkbox<T>, bool> {
  static const _keyboard = EventConfig(keyboardActivation: .space);
  static const _tableKeyboard = EventConfig(keyboardActivation: .button);

  @override
  bool get defaultValue => false;

  CheckboxGroupState? _group;

  // 平台反馈可能包在交互节点之外。切换自绘时移动原节点，避免旧节点卸载时撤销焦点。
  late final _surface = GlobalKey();

  /// 表格的选择列没有可见标签。
  Object? get label => widget._table ? null : widget.label;

  @override
  void didUpdateWidget(Checkbox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 进入分组后丢弃独立控件的本地选择，不让它在切回时复活。
    if (widget._option != null || widget._values != null) receiveValue(false);
  }

  /// 标记与读屏使用同一个三态值。全选按成员判断，不把重复值或失效值算作已选项。
  bool? get checkState {
    final group = _group;
    if (group == null) return widget.indeterminate ? null : value;
    final values = widget._values;
    if (values == null) return group.hasElement(widget._option);
    if (values.isEmpty || group.value.isEmpty) return false;
    if (values.every(group.hasElement)) return true;
    return values.any(group.hasElement) ? null : false;
  }

  /// 数量限制只禁用当前不允许的操作。
  bool get disabled {
    if (widget.disabled) return true;
    final group = _group;
    if (group == null) return false;
    final values = widget._values;
    if (values == null) return group.isLimited(widget._option);
    return values.isEmpty || group.widget.max != null || (group.widget.min ?? 0) > 0 && checkState == true;
  }

  /// 普通选项只切换自身，全选项一次写入整组，表格只通知控制器。
  void toggle([TapEventDetails? event]) {
    if (widget._table) event?.stopPropagation();
    if (!mounted || disabled || event?.defaultPrevented == true) return;
    final group = _group;
    if (group == null) {
      if (widget._table || widget.indeterminate && value) return notifyChanged(checkState != true);
      return setValue(!value);
    }
    final values = widget._values;
    if (values == null) {
      group.toggleElement(widget._option);
    } else if (checkState == true) {
      group.clear();
    } else {
      group._selectAll(values);
    }
  }

  /// 交互区域沿用当前平台的 Checkbox 样式。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() => StyleContext(context).getStyle(Tokens.checkbox) ?? const .new();

  /// 在交互节点内构建标记与标签，平台可按自己的排版实现。
  @protected
  Widget buildContent(BuildContext context);

  /// 在复选框的交互节点上绘制平台反馈。
  @protected
  Widget buildFeedback(Div item) => item;

  /// 自绘标记与读屏使用同一次计算的三态值，标签不引入平台间距。
  Widget _rawContent(BuildContext context, bool? state) {
    final marker = widget.builder!(context, state);
    if (label == null) return marker;
    return Row(
      mainAxisSize: .min,
      children: [
        marker,
        Flexible(child: Div(child: label)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final option = widget._option;
    _group = option == null && widget._values == null ? null : CheckboxGroup.of(context, option: option);
    assert(widget._values == null || _group!.widget.max == null, '设置了 max 的 CheckboxGroup 不支持全选项。');
    final state = checkState;
    final inactive = disabled;
    final item = Div(
      key: widget._table ? null : _surface,
      focusNode: widget.focusNode,
      style: widget._raw ? widget.style : buildDefaultStyle().merge(widget.style),
      disabled: inactive,
      selected: state == true,
      event: inactive ? null : .new(config: widget._table ? _tableKeyboard : _keyboard, onTap: toggle),
      semantics: .new(
        container: widget._table,
        mergeDescendants: true,
        properties: .new(
          label: widget._table ? widget.label as String? : null,
          enabled: !inactive,
          checked: state == true,
          mixed: state == null,
          onTap: inactive ? null : toggle,
        ),
      ),
      child: Builder(builder: widget._raw ? (context) => _rawContent(context, state) : buildContent),
    );
    return widget._raw ? item : buildFeedback(item);
  }
}
