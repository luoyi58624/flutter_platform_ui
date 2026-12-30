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
  static const _defaultItem = Style(
    minWidth: 48,
    minHeight: 36,
    alignment: .center,
    widthFactor: 1,
    heightFactor: 1,
    userSelect: .none,
    cursor: SystemMouseCursors.click,
    bgColor: .new(0xfff4f7fc),
    color: .new(0xff24324a),
    onHover: .new(bgColor: .new(0xffe5edff)),
    onSelected: .new(bgColor: .new(0xff2861dd), color: .new(0xffffffff), iconColor: .new(0xffffffff)),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff24324a), outlineWidth: 2, outlineOffset: -3)),
  );
  // 自定义组件自行管理内容区域，普通文字需要为相邻按钮留出间距。
  static final _textItem = _defaultItem.copyWith(padding: const EdgeInsets.symmetric(horizontal: 10));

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
    if (step == 0 && key != LogicalKeyboardKey.home && key != LogicalKeyboardKey.end) return;
    final enabled = group.items.where((i) => !_disabled(i.value)).map((i) => i.value).toList();
    if (enabled.isEmpty) return;
    final int target;
    if (key == LogicalKeyboardKey.home) {
      target = 0;
    } else if (key == LogicalKeyboardKey.end) {
      target = enabled.length - 1;
    } else {
      target = (enabled.indexOf(value) + step) % enabled.length;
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
      final target = entry.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_disabled(target)) _nodes[target]?.requestFocus();
      });
    }
    // 只转交给本次更新仍可用的项。清空后异步补回不能从用户已进入的其它控件抢焦点。
    _restoreFocus = false;
    final theme = group.inheritTheme ? Div.maybeOf(context)?.getVar<ButtonThemeData>(Tokens.button) : null;
    final height = theme?.heightFor(block: group.block);
    final rounded = theme?.rounded ?? (group.inheritTheme && group.itemStyleBuilder == null ? 6.0 : null);
    final style =
        group.style ??
        group.defaultStyle(context) ??
        (rounded == null ? null : Style(borderRadius: .circular(rounded), clipBehavior: .antiAlias));
    final groupStyle = style?.resolveEnvironment(context);
    late final preset = Style(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      minHeight: height,
      fontSize: theme?.fontSize,
      iconSize: theme?.iconSize,
      bgColor: theme?.bgColor,
      border: theme?.border,
    );

    Widget item(int index) {
      final data = group.items[index];
      final state = ButtonGroupItemState<T>._(group, groupStyle, theme, index, _selected, _disabled);
      final node = _nodes.putIfAbsent(data.value, () => FocusNode(debugLabel: 'ButtonGroup ${data.value}'));
      node.skipTraversal = data != entry;
      void invoke() => _invoke(data.value);
      final row = Div(
        key: ValueKey(data.value),
        focusNode: node,
        autofocus: group.autofocus && data == entry,
        selected: state.selected,
        disabled: state.disabled,
        style:
            data.style ??
            group.itemStyle ??
            group.itemStyleBuilder?.call(context, state) ??
            (theme != null || !group.inheritTheme
                ? preset
                : data.child is Widget
                ? _defaultItem
                : _textItem),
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
            child: _GroupFlex(
              direction: group.axis,
              mainAxisSize: expand ? .max : .min,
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
          );
        },
      ),
    );
  }
}

/// 保留 Flex 的主轴分配和阅读方向，只将各项的交叉轴边界对齐。
class _GroupFlex extends Flex {
  const _GroupFlex({required super.direction, required super.mainAxisSize, required super.children});

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderGroupFlex(
    direction: direction,
    mainAxisSize: mainAxisSize,
    textDirection: getEffectiveTextDirection(context),
  );
}

class _RenderGroupFlex extends RenderFlex {
  _RenderGroupFlex({required super.direction, required super.mainAxisSize, required super.textDirection});

  /// 用实际布局尺寸对齐描边和热区，不向 LayoutBuilder 等自定义内容查询固有尺寸。
  /// 只抬高较小项的交叉轴下限，避免紧约束截断子项后续的尺寸变化通知。
  @override
  void performLayout() {
    super.performLayout();
    final horizontal = direction == Axis.horizontal;
    if (horizontal && mainAxisSize == .min && size.width == constraints.maxWidth) {
      final end = textDirection == .rtl ? firstChild! : lastChild!;
      final right = (end.parentData! as FlexParentData).offset.dx + end.size.width;
      if (right > size.width) _shrinkWideItems();
    }
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (horizontal ? child.size.height == size.height : child.size.width == size.width) continue;
      final bounds = child.constraints;
      child.layout(
        horizontal ? bounds.copyWith(minHeight: size.height) : bounds.copyWith(minWidth: size.width),
        parentUsesSize: true,
      );
      final data = child.parentData! as FlexParentData;
      data.offset = horizontal ? Offset(data.offset.dx, 0) : Offset(0, data.offset.dy);
    }
  }

  /// 非铺满组先按内容收缩；仅在放不下时保留短项原宽，让过宽项分配剩余空间。
  /// 复用 Flex 的 RTL 排布和边界计算。只改变本轮分配，宽度恢复后仍按自然尺寸布局。
  void _shrinkWideItems() {
    final share = size.width / childCount;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child.size.width > share) (child.parentData! as FlexParentData).flex = 1;
    }
    try {
      super.performLayout();
    } finally {
      for (var child = firstChild; child != null; child = childAfter(child)) {
        (child.parentData! as FlexParentData).flex = 0;
      }
    }
  }
}
