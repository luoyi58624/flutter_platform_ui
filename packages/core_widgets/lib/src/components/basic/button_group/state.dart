part of 'button_group.dart';

/// 选中值、表单绑定、焦点和激活均由按钮组持有。平台只需补充样式和反馈。
class ButtonGroupState<D> extends State<ButtonGroup<D>>
    with ModelValueMixin<ButtonGroup<D>, D?>, FormModelValueMixin<ButtonGroup<D>, D?> {
  /// 已合并实例样式的外框，供首尾项读取圆角。
  Style get style => _style;
  late Style _style;

  /// 外框和各项共用本次构建读取的 [Tokens.button]。
  ButtonThemeData get themeData => _themeData;
  late ButtonThemeData _themeData;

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
    final step = switch (key) {
      LogicalKeyboardKey.arrowRight when horizontal => rtl ? -1 : 1,
      LogicalKeyboardKey.arrowLeft when horizontal => rtl ? 1 : -1,
      LogicalKeyboardKey.arrowDown when !horizontal => 1,
      LogicalKeyboardKey.arrowUp when !horizontal => -1,
      _ => 0,
    };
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

  /// 整组只裁剪外侧圆角，描边和分隔线由各平台绘制。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() {
    final rounded = themeData.rounded;
    return .new(borderRadius: rounded == null ? null : .circular(rounded), clipBehavior: .antiAlias);
  }

  /// 与普通按钮共用排版和尺寸。铺满时宽度由布局等分。
  @protected
  @mustCallSuper
  Style buildButtonStyle(int index) {
    return .new(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      minWidth: widget.block ? 0 : themeData.minWidth,
      minHeight: themeData.minHeightFor(block: widget.block),
      fontSize: themeData.fontSize,
      fontWeight: themeData.fontWeight,
      iconSize: themeData.iconSize,
      bgColor: themeData.bgColor,
      padding: themeData.padding,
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

    final button = Div(
      key: ValueKey(id),
      focusNode: node,
      autofocus: widget.autofocus && index == _entry,
      selected: isSelected(index),
      disabled: isDisabled(index),
      style: _itemStyle(index),
      event: Button.wrapEvent(
        event: Event(onKeyDown: (e) => _key(e, id), onFocus: (_) => _focused(id)),
        onTap: (_) => activate(),
      ),
      semantics: buildSemantics(index, activate),
      child: widget.children[index].label,
    );
    return widget.itemBuilder?.call(context, index, button) ?? button;
  }

  final _edges = <int, BorderSide>{};

  /// 平台只决定四边的颜色和宽度。每项保留外侧边及对应的圆角，内侧共用边不占布局空间。
  Style? _itemStyle(int index) {
    final override = widget.itemStyleBuilder?.call(context, index);
    if (override != null) return override;
    final local = widget.itemStyle;
    if (widget.itemBuilder != null) return local;
    var defaults = buildButtonStyle(index);
    if (local?.width != null) defaults = defaults.copyWith(minWidth: null);
    if (local?.height != null) defaults = defaults.copyWith(minHeight: null);
    final border = defaults.border;
    if (border == null || !border.isUniform || local?.border != null) return defaults.merge(local);

    final side = border.borderTop;
    if (side.resolveWidth() > 0) _edges[index] = side;
    final direction = Directionality.of(context);
    final horizontal = widget.axis == .horizontal;
    final first = index == 0, last = index == widget.children.length - 1;
    final top = horizontal || first, bottom = horizontal || last;
    final left = !horizontal || (direction == .rtl ? last : first);
    final right = !horizontal || (direction == .rtl ? first : last);
    final radius = style.borderRadius?.resolve(direction) ?? BorderRadius.zero;
    return defaults
        .copyWith(
          border: Border.only(
            borderTop: top ? side : .none,
            borderBottom: bottom ? side : .none,
            borderLeft: left ? side : .none,
            borderRight: right ? side : .none,
          ),
          borderRadius: BorderRadius.only(
            topLeft: top && left ? radius.topLeft : .zero,
            topRight: top && right ? radius.topRight : .zero,
            bottomLeft: bottom && left ? radius.bottomLeft : .zero,
            bottomRight: bottom && right ? radius.bottomRight : .zero,
          ),
        )
        .merge(local);
  }

  /// 优先跟随选中项，否则取可用一侧。无框或自绘项不强加分隔线。
  _Seam? _seam(int i) {
    final a = _edges[i], b = _edges[i + 1];
    if (a == null || b == null) return null;
    return isSelected(i) || !isSelected(i + 1) && isDisabled(i + 1) ? (i, a) : (i + 1, b);
  }

  /// 保留公共排列和焦点顺序。平台可为整排按钮附加滑选反馈。
  @protected
  Widget buildButtons() {
    if (widget.children.isEmpty) return const SizedBox.shrink();
    _edges.clear();
    final buttons = List<Widget>.generate(widget.children.length, buildButton);
    final owners = _edges.isEmpty ? null : List<_Seam?>.generate(buttons.length - 1, _seam);
    return LayoutBuilder(
      builder: (_, constraints) {
        final fill = widget.block && constraints.hasBoundedWidth;
        final expand = fill && widget.axis == .horizontal;
        return SizedBox(
          width: fill ? constraints.maxWidth : null,
          child: _GroupFlex(
            direction: widget.axis,
            mainAxisSize: expand ? .max : .min,
            dividerOwners: owners,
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
    if (widget.itemBuilder == null) _themeData = StyleContext(context).getVar<ButtonThemeData>(Tokens.button)!;
    final defaults = widget.itemBuilder == null ? buildDefaultStyle() : const Style();
    _style = defaults.merge(widget.style).resolveEnvironment(context);
    return Div(
      style: style,
      semantics: widget.itemBuilder == null ? const .new(container: true, explicitChildNodes: true) : null,
      child: buildButtons(),
    );
  }
}

/// 绘制时可直接读取按钮正在过渡的描边；有平台装饰层时使用该项声明的边。
typedef _Seam = (int, BorderSide);

/// 由同一个 Flex 对齐按钮和绘制共用边，分隔线不占布局空间。
class const _GroupFlex({
  required super.direction,
  required super.mainAxisSize,
  required super.children,
  final List<_Seam?>? dividerOwners,
}) extends Flex {
  @override
  _RenderGroupFlex createRenderObject(BuildContext context) => _RenderGroupFlex(
    direction: direction,
    mainAxisSize: mainAxisSize,
    textDirection: getEffectiveTextDirection(context),
  )..dividerOwners = dividerOwners;

  @override
  void updateRenderObject(BuildContext context, covariant _RenderGroupFlex renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.dividerOwners = dividerOwners;
  }
}

class _RenderGroupFlex extends RenderFlex {
  _RenderGroupFlex({required super.direction, required super.mainAxisSize, required super.textDirection});

  List<_Seam?>? _dividerOwners;
  set dividerOwners(List<_Seam?>? value) {
    if (listEquals(_dividerOwners, value)) return;
    _dividerOwners = value;
    markNeedsPaint();
  }

  /// 在子项之后绘制完整的矩形，居中盖住两项交界，避免异色边框的斜切和细缝。
  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final owners = _dividerOwners;
    if (owners == null || owners.isEmpty || size.isEmpty) return;
    final horizontal = direction == .horizontal;
    final rtl = horizontal && textDirection == .rtl;
    final paint = Paint()..isAntiAlias = false;
    var child = firstChild!;
    for (var i = 0; i < owners.length; i++) {
      final previous = child;
      child = childAfter(previous)!;
      final seam = owners[i];
      if (seam == null) continue;
      final (index, original) = seam;
      final source = index == i ? previous : child;
      final border = source is RenderDiv ? source.committedResolvedStyle.box.border : null;
      final side = (horizontal ? border?.borderTop : border?.borderLeft) ?? original;
      if (side.borderStyle == .none || side.borderColor == null) continue;
      final width = side.resolveWidth();
      if (width <= 0) continue;
      final origin = offset + (child.parentData! as FlexParentData).offset;
      final x = rtl ? origin.dx + child.size.width : origin.dx;
      final Rect rect = horizontal
          ? .fromLTWH(x - width / 2, offset.dy, width, size.height)
          : .fromLTWH(offset.dx, origin.dy - width / 2, size.width, width);
      paint.color = side.borderColor!;
      context.canvas.drawRect(rect, paint);
    }
  }

  /// 用实际布局尺寸对齐描边和热区，不向 LayoutBuilder 等自定义内容查询固有尺寸。
  /// 只抬高较小项的交叉轴下限，避免紧约束截断子项后续的尺寸变化通知。
  @override
  void performLayout() {
    super.performLayout();
    final horizontal = direction == .horizontal;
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
