part of 'radio.dart';

/// 只管理选中值，不限制子项布局。[required] 为 false 时允许再次点击清空。
class const RadioGroup<T>({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,
  final bool required = true,
  required final Widget child,
}) extends ModelValue<T?> {
  /// 读取最近的单选组。传 [option] 时仅订阅该项，省略则订阅整组选择。
  static RadioGroupScope of(BuildContext context, {Object? option}) =>
      context.dependOnInheritedWidgetOfExactType<_RadioGroupInherited>(aspect: option)!.scope;

  @override
  RadioGroupScope<T> createState() => ._();
}

/// 选项和表单共用这一份值，null 表示未选择。
class RadioGroupScope<T>._()
    extends State<RadioGroup<T>>
    with ModelValueMixin<RadioGroup<T>, T?>, FormModelValueMixin<RadioGroup<T>, T?> {
  final _traversal = _RadioTraversalPolicy();

  /// 可取消的组再次选择同一项时清空。外部模型同步和表单重置不走交互入口。
  @override
  void setValue(T? next) {
    if (mounted) super.setValue(!widget.required && next == value ? null : next);
  }

  @override
  Widget build(BuildContext context) =>
      FocusTraversalGroup(policy: _traversal, child: _RadioGroupInherited(this, value, widget.required, widget.child));
}

/// 保存本帧快照。改选只影响新旧两项，必选规则变化才影响所有选项。
class const _RadioGroupInherited(final RadioGroupScope scope, final Object? value, final bool required, Widget child)
    extends InheritedModel<Object> {
  this : super(child: child);

  @override
  bool updateShouldNotify(_RadioGroupInherited old) => value != old.value || required != old.required;
  @override
  bool updateShouldNotifyDependent(_RadioGroupInherited old, Set<Object> keys) =>
      required != old.required || keys.contains(old.value) || keys.contains(value);
}

/// Tab 只停一次；方向键按当前阅读顺序循环，不改写调用方的焦点节点。
class _RadioTraversalPolicy extends ReadingOrderTraversalPolicy {
  RadioState? _item(FocusNode node) {
    final target = node.context;
    if (target is! DivElement || FocusTraversalGroup.maybeOfNode(node) != this) return null;
    if (target.widget.semantics?.properties.inMutuallyExclusiveGroup != true) return null;
    return target.findAncestorStateOfType<RadioState>();
  }

  @override
  Iterable<FocusNode> sortDescendants(Iterable<FocusNode> descendants, FocusNode currentNode) {
    final radios = descendants.where((n) => _item(n) != null).toSet();
    final active = radios.contains(currentNode) ? currentNode : radios.where((n) => _item(n)!.checked).firstOrNull;
    final entry = active ?? ReadingOrderTraversalPolicy.sort(radios).firstOrNull;
    return super.sortDescendants(descendants.where((n) => n == entry || !radios.contains(n)), currentNode);
  }

  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    if (_item(currentNode) == null) return super.inDirection(currentNode, direction);
    final scope = currentNode.nearestScope!;
    final nodes = scope.traversalDescendants.where((n) => n.nearestScope == scope && _item(n) != null);
    final order = ReadingOrderTraversalPolicy.sort(nodes).toList();
    final i = order.indexOf(currentNode);
    if (i < 0 || order.length < 2) return true;
    final rtl = currentNode.context?.getInheritedWidgetOfExactType<Directionality>()?.textDirection == .rtl;
    final next = direction == .down || (rtl ? direction == .left : direction == .right);
    final node = order[(i + (next ? 1 : -1)) % order.length];
    FocusUtil.requestFocus(node, reason: .keyboard, ensureVisible: true);
    final item = _item(node)!;
    if (!item.checked) item.toggle(); // 移动焦点不是再次点击，不取消已选项。
    return true;
  }
}
