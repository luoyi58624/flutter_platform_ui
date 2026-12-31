part of 'button_group.dart';

/// 选中值、表单绑定、焦点和激活均由按钮组持有。平台只需补充样式和反馈。
class ButtonGroupState<D> extends State<ButtonGroup<D>>
    with ModelValueMixin<ButtonGroup<D>, D?>, FormModelValueMixin<ButtonGroup<D>, D?> {
  /// 已合并实例样式的外框，供首尾项读取圆角。
  Style get style => _style;
  late Style _style;

  /// 普通命令组不读写表单，也不保留上次点击的值。
  @override
  bool get formBound => widget.mode != null && super.formBound;

  @override
  D? get defaultValue {
    if (widget.mode == null || widget.mode == .single && null is D) return null;
    throw FlutterError('ButtonGroup<$D> 需要提供 value、modelValue 或表单值。');
  }

  @override
  void setValue(covariant D next) {
    if (widget.mode != null) super.setValue(next);
  }

  @override
  void notifyChanged(D? next) => widget.onChanged?.call(next as D);

  /// 始终使用同一个标识读写选择、定位焦点和保留子树。
  Object idAt(int index) => widget.children[index].value ?? index;

  /// 越界相邻项视为未选中，方便平台计算共用边。
  bool isSelected(int index) {
    if (index < 0 || index >= widget.children.length) return false;
    return switch (widget.mode) {
      null => false,
      .single => value == idAt(index),
      .multi => _selection.contains(idAt(index)),
    };
  }

  /// 数量限制按当前模型判断，不依赖上一帧画出的选中状态。
  bool isDisabled(int index) {
    if (index < 0 || index >= widget.children.length || widget.disabled || widget.children[index].disabled == true) {
      return true;
    }
    final min = widget.min, max = widget.max;
    if (min == null && max == null) return false;
    return isSelected(index) ? min != null && _selection.length <= min : max != null && _selection.length >= max;
  }

  Iterable<Object?> get _selection => switch (value) {
    List list => list,
    Set set => set,
    _ => throw ArgumentError.value(value, 'value', '多选值必须是 List 或 Set'),
  };

  /// 点击、键盘和读屏共用的激活入口。命令组重复点击也通知，选择组只通知实际变化。
  void activateItem(int index) {
    if (!mounted || isDisabled(index)) return;
    final id = idAt(index);
    switch (widget.mode) {
      case null:
        widget.onChanged?.call(id as D);
      case .single:
        setValue(value == id && !widget.mandatory && null is D ? null as D : id as D);
      case .multi:
        final current = _selection;
        final selected = current.contains(id);
        if (selected && widget.mandatory && current.length == 1) return;
        // 从原集合复制，保留泛型实参；选项本身也可以是集合。
        if (current is Set<Object?>) {
          final next = current.toSet();
          selected ? next.remove(id) : next.add(id);
          setValue(next as D);
        } else {
          final next = current.toList();
          selected ? next.remove(id) : next.add(id);
          setValue(next as D);
        }
    }
  }

  final _nodes = <Object, FocusNode>{};
  final _indices = <Object, int>{};
  Object? _lastFocus;
  bool _focusScheduled = false;
  bool _restoreFocus = false;

  void _indexItems() {
    _indices.clear();
    for (var i = 0; i < widget.children.length; i++) {
      _indices[idAt(i)] = i;
    }
    assert(_indices.length == widget.children.length, 'ButtonGroup 的选项标识必须唯一');
  }

  @override
  void initState() {
    super.initState();
    _indexItems();
  }

  @override
  void didUpdateWidget(ButtonGroup<D> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mode != oldWidget.mode) receiveValue(initialValue);
    _indexItems();
    for (final id in _nodes.keys.where((id) => !_indices.containsKey(id)).toList()) {
      final node = _nodes.remove(id)!;
      _restoreFocus |= node.hasFocus;
      node.dispose();
    }
  }

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Div 可能在布局中重新接上已持焦的节点，帧末再更新 Tab 遍历入口。
  void _focused(Object id) {
    if (_lastFocus == id) return;
    _lastFocus = id;
    if (_focusScheduled) return;
    _focusScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusScheduled = false;
      if (mounted) setState(() {});
    });
  }

  /// 优先保留上次焦点，其次进入已选项。全部禁用后不在恢复时抢回焦点。
  int? _focusEntry() {
    final enabled = _indices.values.where((i) => !isDisabled(i));
    final previous = _indices[_lastFocus];
    final entry = previous != null && !isDisabled(previous)
        ? previous
        : enabled.where(isSelected).firstOrNull ?? enabled.firstOrNull;
    if (entry != null &&
        (_restoreFocus || _nodes.entries.any((e) => e.value.hasFocus && isDisabled(_indices[e.key]!)))) {
      final id = idAt(entry);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _indices[id];
        if (mounted && target != null && !isDisabled(target)) _nodes[id]?.requestFocus();
      });
    }
    _restoreFocus = false;
    return entry;
  }

  /// 箭头仅移动焦点，激活仍交给基础按钮的 Enter/Space 生命周期。
  void _key(KeyEventDetails event, Object id) {
    final key = event.logicalKey;
    final horizontal = widget.axis == .horizontal;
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
    if (step == 0 && key != LogicalKeyboardKey.home && key != LogicalKeyboardKey.end) return;
    final enabled = _indices.values.where((i) => !isDisabled(i)).toList();
    if (enabled.isEmpty || !_indices.containsKey(id)) return;
    final int target;
    if (key == LogicalKeyboardKey.home) {
      target = 0;
    } else if (key == LogicalKeyboardKey.end) {
      target = enabled.length - 1;
    } else {
      target = (enabled.indexOf(_indices[id]!) + step) % enabled.length;
    }
    event.preventDefault();
    event.stopPropagation();
    _nodes[idAt(enabled[target])]?.requestFocus();
  }

  /// 外框和各项使用同一份 [Tokens.button]，组内只保留外侧圆角。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() {
    final theme = StyleContext(context).getVar<ButtonThemeData>(Tokens.button);
    return .new(borderRadius: theme?.rounded == null ? null : .circular(theme!.rounded!), clipBehavior: .antiAlias);
  }

  /// 与普通按钮共用排版和尺寸。铺满时宽度由布局等分。
  @protected
  @mustCallSuper
  Style buildButtonStyle(int index) {
    final theme = StyleContext(context).getVar<ButtonThemeData>(Tokens.button);
    if (theme == null) return widget.children[index].label is Widget ? _defaultItem : _textItem;
    final width = theme.borderWidth ?? (theme.borderColor == null ? 0.0 : 1.0);
    return .new(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      minWidth: widget.block ? 0 : theme.minWidth,
      minHeight: theme.minHeightFor(block: widget.block),
      fontSize: theme.fontSize,
      fontWeight: theme.fontWeight,
      iconSize: theme.iconSize,
      bgColor: theme.bgColor,
      padding: theme.padding,
      border: width > 0 ? .all(borderWidth: width, borderColor: theme.borderColor) : null,
      onSelected: _defaultItem.onSelected,
      onDisabled: _defaultItem.onDisabled,
      onFocusVisible: _defaultItem.onFocusVisible,
    );
  }

  /// 只有单选项属于互斥组，普通命令没有选中语义。
  @protected
  Semantics buildSemantics(int index, VoidCallback activate) {
    final disabled = isDisabled(index);
    return .new(
      container: true,
      mergeDescendants: true,
      properties: SemanticsProperties(
        button: true,
        selected: widget.mode == null ? null : isSelected(index),
        inMutuallyExclusiveGroup: widget.mode == .single,
        enabled: !disabled,
        onTap: disabled ? null : activate,
      ),
    );
  }

  int? _entry;

  /// 组内各项只有一个交互节点，平台可以在这个节点上添加反馈。
  @protected
  Widget buildButton(int index) {
    final id = idAt(index);
    final node = _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'ButtonGroup $id'));
    node.skipTraversal = index != _entry;
    // 语义和按键可能保留上一帧的回调，重排后仍只激活原选项。
    void activate() {
      final current = _indices[id];
      if (current != null) activateItem(current);
    }

    var defaults = widget.inheritTheme ? buildButtonStyle(index) : const Style();
    final local = widget.itemStyle;
    if (local?.width != null) defaults = defaults.copyWith(minWidth: null);
    if (local?.height != null) defaults = defaults.copyWith(minHeight: null);
    final button = Div(
      key: ValueKey(id),
      focusNode: node,
      autofocus: widget.autofocus && index == _entry,
      selected: isSelected(index),
      disabled: isDisabled(index),
      style: widget.itemStyleBuilder?.call(context, index) ?? defaults.merge(local),
      event: Button.wrapEvent(
        event: Event(onKeyDown: (e) => _key(e, id), onFocus: (_) => _focused(id)),
        onTap: (_) => activate(),
      ),
      semantics: buildSemantics(index, activate),
      child: widget.children[index].label,
    );
    return widget.itemBuilder?.call(context, index, button) ?? button;
  }

  /// 保留公共排列和焦点顺序。平台可为整排按钮附加滑选反馈。
  @protected
  Widget buildButtons() {
    final buttons = List<Widget>.generate(widget.children.length, buildButton);
    return LayoutBuilder(
      builder: (_, constraints) {
        final fill = widget.block && constraints.hasBoundedWidth;
        if (widget.children.isEmpty) return const SizedBox.shrink();
        final expand = fill && widget.axis == .horizontal;
        return SizedBox(
          width: fill ? constraints.maxWidth : null,
          child: _GroupFlex(
            direction: widget.axis,
            mainAxisSize: expand ? .max : .min,
            children: [
              for (var i = 0; i < widget.children.length; i++)
                Flexible(
                  key: ValueKey(idAt(i)),
                  flex: expand ? 1 : 0,
                  fit: expand ? .tight : .loose,
                  child: buttons[i],
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _entry = _focusEntry();
    final defaults = widget.inheritTheme ? buildDefaultStyle() : const Style();
    _style = defaults.merge(widget.style).resolveEnvironment(context);
    return Div(
      style: style,
      semantics: widget.semantics ?? const Semantics(container: true, explicitChildNodes: true),
      child: buildButtons(),
    );
  }
}
