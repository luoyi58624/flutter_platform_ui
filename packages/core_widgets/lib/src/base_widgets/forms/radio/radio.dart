import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../foundation/toggle.dart';

/// 独立的布尔控件，默认未选中。点击或松开空格切换，不自动接入分组或表单。
class const Radio({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 分组模式只向 onChanged 发出请求，勾选结果由分组通过 value 回传。
  /// 不提前改本地值，避免同一帧内拒绝请求或连续改选时留下错误的标记。
  final bool grouped = false,

  /// 禁止交互和聚焦，不改变选中状态。
  final bool disabled = false,

  /// 是否允许再次点击取消选中。
  final bool toggleable = true,

  /// 标记旁的文字或内容，和圆点共用点击、焦点与读屏区域。
  final Object? label,

  /// 作用于交互区域，可通过 [Style.onSelected] 等变体定制外观。
  final Style? style,

  /// 由调用方持有的焦点节点。
  final FocusNode? focusNode,

  /// 装饰已配置交互和语义的视图，例如让波纹只在标记处扩散。
  /// 必须保留传入视图，不要另建点击或键盘状态机。
  final Widget Function(Div item)? itemBuilder,

  /// 替换默认圆点，可通过 [Div.of] 读取选中态。只传 [style] 时保留纯样式绘制。
  final WidgetBuilder? builder,
}) extends ModelValue<bool> {
  @override
  State<Radio> createState() => _RadioState();
}

class _RadioState extends ToggleState<Radio> {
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
  void didUpdateWidget(covariant Radio oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 独立模式内的点击可能已改变本地值，此时两个 widget.value 仍然相同。
    if (widget.grouped && !oldWidget.grouped) receiveValue(widget.value ?? false);
  }

  @override
  void toggle() {
    if (widget.disabled) return;
    if (widget.grouped) {
      notifyChanged(!value);
    } else if (!value || widget.toggleable) {
      setValue(!value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showMark = widget.builder == null && (widget.style == null || widget.label != null);
    final item = buildToggle(
      focusNode: _focusNode(),
      style: widget.style ?? StyleContext(context).getStyle(Tokens.radio),
      disabled: widget.disabled,
      semantics: Semantics(
        mergeDescendants: true,
        properties: SemanticsProperties(
          enabled: !widget.disabled,
          toggled: widget.grouped ? null : value,
          checked: widget.grouped ? value : null,
          inMutuallyExclusiveGroup: widget.grouped,
          onTap: widget.disabled ? null : toggle,
        ),
      ),
      builder: widget.builder,
      label: widget.label,
      indicator: !showMark
          ? null
          : Div(
              style: .new(
                width: 18,
                height: 18,
                borderRadius: const .all(.circular(9)),
                border: value
                    ? const .all(borderWidth: 5, borderColor: .new(0xff2861dd))
                    : const .all(borderWidth: 1.5, borderColor: .new(0xff78869b)),
              ),
            ),
    );
    return widget.itemBuilder?.call(item) ?? item;
  }
}

/// 分组内部使用。只在遍历时读取当前布局顺序，避免注册顺序、重排、RTL 和换行互相干扰。
/// 不改写外部节点的 skipTraversal，也不影响组里的其他输入和独立布尔控件。
class RadioTraversalPolicy extends ReadingOrderTraversalPolicy {
  final _members = <FocusNode, _RadioState>{};

  @override
  Iterable<FocusNode> sortDescendants(Iterable<FocusNode> descendants, FocusNode currentNode) {
    if (_members.length < 2) return super.sortDescendants(descendants, currentNode);

    // 从已有焦点离组时直接跳出。进入有选中项的组时先过滤再排序，
    // 让大组的非目标项不参与逐行几何排序，也不修改外部焦点节点。
    final entry = _members.containsKey(currentNode)
        ? currentNode
        : descendants.where((node) => _members[node]?.value == true).firstOrNull;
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
    if (!item.value) item.toggle();
    return true;
  }
}
