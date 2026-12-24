part of 'button_group.dart';

/// 只管理组内的稳定焦点、布局和统一激活，值由现有分组模型提供。
class _GroupBody<T> extends StatefulWidget {
  const _GroupBody({required this.group, this.selected, this.restricted, this.activate});
  final ButtonGroup<T> group;
  final bool Function(T)? selected, restricted;
  final ValueChanged<T>? activate;
  @override
  State<_GroupBody<T>> createState() => _GroupBodyState<T>();
}

class _GroupBodyState<T> extends State<_GroupBody<T>> {
  final _nodes = <T, FocusNode>{};
  late Map<T, ButtonGroupItem<T>> _items;
  T? _lastFocus;
  bool _focusScheduled = false;
  bool _restoreFocus = false;
  ButtonGroup<T> get group => widget.group;
  bool _selected(T v) => widget.selected?.call(v) ?? false;
  bool _disabled(T value) =>
      group.disabled || _items[value]?.disabled != false || (widget.restricted?.call(value) ?? false);

  /// 行样式、共享边和键盘遍历都要查询禁用态，每次接收数据只按业务值索引一次。
  void _indexItems() {
    _items = {for (final item in group.items) item.value: item};
    assert(_items.length == group.items.length, 'ButtonGroup.items 的 value 必须唯一');
  }

  @override
  void initState() {
    super.initState();
    _indexItems();
  }

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// 在接收新数据时释放已移除的内部节点，按业务值保持仍存在的焦点身份。
  @override
  void didUpdateWidget(_GroupBody<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _indexItems();
    final removed = _nodes.keys.where((v) => !_items.containsKey(v)).toList();
    for (final v in removed) {
      final node = _nodes.remove(v)!;
      _restoreFocus |= node.hasFocus;
      node.dispose();
    }
  }

  /// Div 可能在布局中重新接上已持焦的节点；将遍历入口刷新放到帧末，避免构建期 setState。
  void _focused(T value) {
    if (_lastFocus == value) return;
    _lastFocus = value;
    if (_focusScheduled) return;
    _focusScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusScheduled = false;
      if (mounted) setState(() {});
    });
  }

  void _invoke(T value) {
    if (!mounted || _disabled(value)) return;
    widget.activate?.call(value);
    _items[value]?.onPressed?.call();
  }

  /// 箭头仅移动焦点，激活仍交给基础按钮的 Enter/Space 生命周期。
  void _key(KeyEventDetails event, T value) {
    final enabled = group.items.where((i) => !_disabled(i.value)).map((i) => i.value).toList();
    if (enabled.isEmpty) return;
    final key = event.logicalKey;
    final horizontal = group.axis == .horizontal;
    final rtl = Directionality.of(context) == .rtl;
    final step = horizontal
        ? key == LogicalKeyboardKey.arrowRight
              ? (rtl ? -1 : 1)
              : key == LogicalKeyboardKey.arrowLeft
              ? (rtl ? 1 : -1)
              : 0
        : key == LogicalKeyboardKey.arrowDown
        ? 1
        : key == LogicalKeyboardKey.arrowUp
        ? -1
        : 0;
    final int target;
    if (key == LogicalKeyboardKey.home) {
      target = 0;
    } else if (key == LogicalKeyboardKey.end) {
      target = enabled.length - 1;
    } else if (step != 0) {
      target = (enabled.indexOf(value) + step) % enabled.length;
    } else {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
    _nodes[enabled[target]]?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = group.items.where((i) => !_disabled(i.value)).toList();
    final entry =
        enabled.where((i) => i.value == _lastFocus).firstOrNull ??
        enabled.where((i) => _selected(i.value)).firstOrNull ??
        enabled.firstOrNull;
    if (entry != null && (_restoreFocus || _nodes.entries.any((e) => e.value.hasFocus && _disabled(e.key)))) {
      _restoreFocus = false;
      final target = entry.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_disabled(target)) _nodes[target]?.requestFocus();
      });
    }
    final style = group.defaultStyle(context)?.merge(group.style) ?? group.style;
    final groupStyle = style?.resolveEnvironment(context);

    Widget item(int index) {
      final data = group.items[index];
      final state = ButtonGroupItemState<T>._(group, groupStyle, index, _selected, _disabled);
      final node = _nodes.putIfAbsent(data.value, () => FocusNode(debugLabel: 'ButtonGroup ${data.value}'));
      node.skipTraversal = data != entry;
      void invoke() => _invoke(data.value);
      final row = Div(
        key: ValueKey(data.value),
        focusNode: node,
        autofocus: group.autofocus && data == entry,
        selected: state.selected,
        disabled: state.disabled,
        style: Style(
          alignment: .center,
          widthFactor: 1,
          heightFactor: 1,
        ).merge(group.itemStyleBuilder?.call(context, state)).merge(group.itemStyle).merge(data.style),
        event: Button.wrapEvent(
          event: Event(onKeyDown: (e) => _key(e, data.value), onFocus: (_) => _focused(data.value)),
          onTap: (_) => invoke(),
        ),
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          properties: SemanticsProperties(
            button: true,
            selected: group.selection == .none ? null : state.selected,
            inMutuallyExclusiveGroup: group.selection == .single,
            enabled: !state.disabled,
            label: data.semanticLabel,
            onTap: state.disabled ? null : invoke,
          ),
        ),
        child: data.child,
      );
      return KeyedSubtree(key: ValueKey(data.value), child: group.itemBuilder?.call(context, state, row) ?? row);
    }

    return Div(
      style: style,
      semantics: group.semantics ?? Semantics(container: true, explicitChildNodes: true),
      child: LayoutBuilder(
        builder: (_, constraints) {
          final fill = group.block && constraints.hasBoundedWidth;
          if (group.items.isEmpty) return const SizedBox.shrink();
          final expand = fill && group.axis == .horizontal;
          // Flex 和外壳身份不随横竖模式改变，保留正文与已附着的焦点节点。
          return SizedBox(
            width: fill ? constraints.maxWidth : null,
            child: IntrinsicWidth(
              child: Flex(
                direction: group.axis,
                mainAxisSize: expand ? .max : .min,
                crossAxisAlignment: group.axis == .vertical ? .stretch : .center,
                children: [
                  for (var i = 0; i < group.items.length; i++)
                    Flexible(
                      key: ValueKey(group.items[i].value),
                      flex: expand ? 1 : 0,
                      fit: expand ? .tight : .loose,
                      child: item(i),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
