part of 'radio.dart';

/// 单选框的分组订阅、独立值和键盘操作。平台只需绘制内容与反馈。
abstract class RadioState<T> extends ToggleState<Radio<T>, Object?> with FormModelValueMixin<Radio<T>, Object?> {
  @override
  bool get defaultValue => false;

  /// 独立模式不读取分组；组内直接查询当前选择，不复制一份布尔值。
  RadioGroupScope? get group => _group;
  RadioGroupScope? _group;

  @override
  bool get checked => widget.isToggle ? value == true : group!.modelValue == widget.value;

  /// 是否禁用当前选项。
  bool get disabled => widget.disabled;

  FocusNode? _internal;
  FocusNode? _registered;
  RadioTraversalPolicy? _policy;

  /// 使用交互 Div 本身的焦点节点，不在标记或标签上增加第二个落点。
  FocusNode? _focusNode() {
    final policy = widget.grouped && !widget.disabled ? FocusTraversalGroup.maybeOf(context) : null;
    if (policy is! RadioTraversalPolicy) {
      if (_policy != null) _unlink();
      return widget.focusNode;
    }
    final node = widget.focusNode ?? (_internal ??= FocusNode(debugLabel: 'Radio'));
    if (_policy != policy || _registered != node) {
      _unlink();
      _policy = policy;
      _registered = node;
      policy._members[node] = this;
    }
    return node;
  }

  void _unlink() {
    if (_policy?._members[_registered] == this) _policy!._members.remove(_registered);
    _registered = null;
    _policy = null;
  }

  @override
  void deactivate() {
    _unlink();
    super.deactivate();
  }

  @override
  void dispose() {
    _internal?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant Radio<T> oldWidget) {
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
      final selecting = owner.modelValue != widget.value;
      owner.modelValue = widget.value;
      if (selecting) widget._onSelected?.call(widget.value as T);
    } else if (widget.grouped) {
      notifyChanged(!checked);
    } else if (!checked || widget.toggleable) {
      setValue(!checked);
    }
  }

  /// 交互区域沿用当前平台的 Radio 样式。
  @override
  @mustCallSuper
  Style buildDefaultStyle() => StyleContext(context).getStyle(Tokens.radio) ?? const .new();

  /// 在交互节点内构建标记与标签，平台可按自己的排版实现。
  @protected
  Widget buildContent(BuildContext context);

  @override
  Widget build(BuildContext context) {
    _group = widget.isToggle ? null : RadioGroup.of(context, option: widget.value);
    return buildToggle(
      itemBuilder: widget.itemBuilder,
      focusNode: _focusNode(),
      style: widget.style,
      disabled: disabled,
      semantics: .new(
        container: widget.semanticLabel != null,
        mergeDescendants: true,
        properties: SemanticsProperties(
          label: widget.semanticLabel,
          enabled: !disabled,
          toggled: widget.grouped ? null : checked,
          checked: widget.grouped ? checked : null,
          inMutuallyExclusiveGroup: widget.grouped,
          onTap: disabled ? null : toggle,
        ),
      ),
      builder: buildContent,
    );
  }
}

/// 分组内部使用。只在遍历时读取当前布局顺序，避免注册顺序、重排、RTL 和换行互相干扰。
/// 不改写外部节点的 skipTraversal，也不影响组里的其他输入和独立布尔控件。
class RadioTraversalPolicy extends ReadingOrderTraversalPolicy {
  final _members = <FocusNode, RadioState>{};

  @override
  Iterable<FocusNode> sortDescendants(Iterable<FocusNode> descendants, FocusNode currentNode) {
    if (_members.length < 2) return super.sortDescendants(descendants, currentNode);

    // 从已有焦点离组时直接跳出。进入有选中项的组时先过滤再排序，
    // 让大组的非目标项不参与逐行几何排序，也不修改外部焦点节点。
    final entry = _members.containsKey(currentNode)
        ? currentNode
        : descendants.where((node) => _members[node]?.checked == true).firstOrNull;
    if (entry != null) {
      return super.sortDescendants(
        descendants.where((node) => node == entry || !_members.containsKey(node)),
        currentNode,
      );
    }

    // 无选项或已选项不可遍历时，保留阅读顺序中的第一个可用按钮。
    final sorted = super.sortDescendants(descendants, currentNode);
    final first = sorted.where(_members.containsKey).firstOrNull;
    return sorted.where((node) => node == first || !_members.containsKey(node));
  }

  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    if (!_members.containsKey(currentNode)) return super.inDirection(currentNode, direction);
    if (_members.length < 2) return true;
    final rtl = currentNode.context?.getInheritedWidgetOfExactType<Directionality>()?.textDirection == .rtl;
    final forward = switch (direction) {
      .left => rtl,
      .right => !rtl,
      .up => false,
      .down => true,
    };
    final scope = currentNode.nearestScope;
    final active = _members.keys.where(
      (node) => node.canRequestFocus && !node.skipTraversal && node.nearestScope == scope,
    );
    final ordered = ReadingOrderTraversalPolicy.sort(active).toList();
    final index = ordered.indexOf(currentNode);
    if (index < 0 || ordered.length < 2) return true;
    final next = ordered[(index + (forward ? 1 : -1)) % ordered.length];
    final item = _members[next]!;
    FocusUtil.requestFocus(next, reason: .keyboard, ensureVisible: true);
    // 方向键只选中；回到已选项不等同于再次点击，不触发可选组的反选。
    if (!item.checked) item.toggle();
    return true;
  }
}
