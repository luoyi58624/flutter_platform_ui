part of 'index.dart';

/// 连续排列的按钮组，子项由 [ElOption] 声明，外观由当前平台统一构建。
///
/// 每项以 [ElOption.value] 标识，未指定时使用索引。
class ElButtonGroup<D> extends ElModelValue<D> {
  /// 普通按钮组。每次点击都通过 [onChanged] 返回该项的值，不保留选中状态。
  const ElButtonGroup({
    super.key,
    super.onChanged,
    required this.children,
    this.style,
    this.block = false,
    this.axis = Axis.horizontal,
  }) : mode = null,
       mandatory = false;

  /// 单选组；可空类型可取消选择，非空类型或 [mandatory] 会保留选中项。
  const ElButtonGroup.single({
    super.key,
    required this.children,
    this.style,
    super.value,
    super.modelValue,
    super.onChanged,
    this.mandatory = false,
    this.block = false,
    this.axis = Axis.horizontal,
  }) : mode = ElModelValueType.single;

  /// 多选组，传入 List 或 Set 初值／模型；切换时复制集合，保留元素类型。
  const ElButtonGroup.multi({
    super.key,
    required this.children,
    this.style,
    super.value,
    super.modelValue,
    super.onChanged,
    this.mandatory = false,
    this.block = false,
    this.axis = Axis.horizontal,
  }) : mode = ElModelValueType.multi,
       assert(value != null || modelValue != null, '多选组需要 List 或 Set 初值／模型');

  /// 按钮内容取自 [ElOption.label]。
  final List<ElOption> children;

  /// 每一项共用的样式，组内相邻圆角和分隔线由按钮组处理。
  final ElButtonStyle? style;

  /// 在主轴有界时由各项均分可用空间。
  final bool block;

  /// 排列方向。
  final Axis axis;

  /// 至少保留一个选中项。
  final bool mandatory;

  /// null 为普通操作组；single / multi 为选择组。
  final ElModelValueType? mode;

  @override
  ElButtonGroupState<D> createState() => ElButtonGroupState<D>();
}

/// 按钮组的公共状态。切换平台外观时复用同一份选值和模型监听。
class ElButtonGroupState<D> extends State<ElButtonGroup<D>> with ElModelValueMixin<ElButtonGroup<D>, D?> {
  /// 普通操作组没有选择模式，即使 D 不可空，也没有选中值。
  ElModelValueType? get mode => widget.mode;

  @override
  D? get defaultValue {
    if (mode == null || null is D) return null;
    throw FlutterError('ElButtonGroup<$D> 需要提供 value 或 modelValue。');
  }

  @override
  void didUpdateWidget(ElButtonGroup<D> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 同一个 key 可以从选择组切回操作组，此时必须丢弃原来的选择。
    if (mode != oldWidget.mode) receiveValue(initialValue);
  }

  /// 值绑定沿用声明中的 D，只有普通组允许额外的空状态。
  @override
  void setValue(covariant D next) {
    if (mode != null) super.setValue(next);
  }

  @override
  void notifyChanged(D? next) => widget.onChanged?.call(next as D);

  /// 优先使用业务标识；未指定时使用子项索引。
  Object idAt(int index) => widget.children[index].value ?? index;

  /// 读取单选或多选组内该项的选中状态。
  bool isSelected(int index) => switch (mode) {
    null => false,
    ElModelValueType.single => value == idAt(index),
    ElModelValueType.multi => (value as Iterable).contains(idAt(index)),
  };

  /// 读取条目自身的禁用状态。
  bool isDisabled(int index) => widget.children[index].disabled == true;

  /// 普通组直接通知点击，选择组通过值绑定通知变更。
  void activateItem(int index) {
    if (isDisabled(index)) return;
    final id = idAt(index);
    switch (mode) {
      case null:
        widget.onChanged?.call(id as D);
      case ElModelValueType.single:
        setValue(value == id && !widget.mandatory && null is D ? null as D : id as D);
      case ElModelValueType.multi:
        _toggle(id);
    }
  }

  void _toggle(Object id) {
    final current = value;
    final Iterable items = switch (current) {
      List list => list,
      Set set => set,
      _ => throw ArgumentError.value(current, 'value', '多选值必须为 List 或 Set'),
    };
    final selected = items.contains(id);
    if (selected && widget.mandatory && items.length == 1) return;
    // 在原集合上调用复制方法，保留元素的运行时类型，不修改调用方的集合。
    final dynamic next = items is Set ? items.toSet() : items.toList();
    selected ? next.remove(id) : next.add(id);
    setValue(next as D);
  }

  @override
  Widget build(BuildContext context) {
    final children = widget.children;
    assert(
      mode == null || {for (var i = 0; i < children.length; i++) idAt(i)}.length == children.length,
      '组内按钮的选择标识必须唯一',
    );
    final builder = ElComponentProvider.of(context).buttonGroupStyleBuilder;
    final horizontal = widget.axis == .horizontal;
    final direction = Directionality.of(context);
    final rtl = direction == .rtl;
    final items = <Widget>[];
    ElBorder? previous;
    for (var i = 0; i < children.length; i++) {
      final label = children[i].label;
      final selected = isSelected(i);
      final preset =
          builder?.call(
            context,
            icon: label is IconData || label is ElIcon,
            selectable: mode != null,
            selected: selected,
          ) ??
          const ElStyle();
      final face = _resolveStyle(preset, block: widget.block, style: widget.style);
      final first = i == 0, last = i == children.length - 1;
      final left = !horizontal || (rtl ? last : first);
      final right = !horizontal || (rtl ? first : last);
      final top = horizontal || first;
      final bottom = horizontal || last;
      final radius = face.borderRadius?.resolve(direction);
      final joined = face.copyWith(
        borderRadius: radius?.copyWith(
          topLeft: left && top ? null : Radius.zero,
          topRight: right && top ? null : Radius.zero,
          bottomLeft: left && bottom ? null : Radius.zero,
          bottomRight: right && bottom ? null : Radius.zero,
        ),
        border: _joinBorder(face.border, previous, last, rtl),
      );
      previous = selected ? face.border : null;
      items.add(
        _buttonSurface(
          key: ValueKey(mode == null ? i : idAt(i)),
          style: joined,
          selected: selected,
          disabled: isDisabled(i),
          onPressed: () => activateItem(i),
          child: label,
        ),
      );
    }

    Widget layout({bool expand = false, bool stretch = false}) {
      final entries = expand ? [for (final item in items) Expanded(child: item)] : items;
      if (horizontal) return Row(mainAxisSize: .min, children: entries);
      final column = Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: entries);
      return stretch ? column : IntrinsicWidth(child: column);
    }

    final group = ElView(
      semantics: ElSemantics(container: true, explicitChildNodes: true),
      child: widget.block
          ? LayoutBuilder(
              builder: (_, constraints) => layout(
                expand: horizontal ? constraints.hasBoundedWidth : constraints.hasBoundedHeight,
                stretch: constraints.hasBoundedWidth,
              ),
            )
          : layout(),
    );
    return widget.block ? group : UnconstrainedBox(child: group);
  }

  // 分隔线只画在后一项的起始边，前一项选中时沿用它的高亮边。
  ElBorder? _joinBorder(ElBorder? border, ElBorder? previous, bool last, bool rtl) {
    if (border == null) return null;
    var top = border.borderTop, bottom = border.borderBottom;
    var left = border.borderLeft, right = border.borderRight;
    if (widget.axis == .vertical) {
      top = previous?.borderBottom ?? top;
      if (!last) bottom = .none;
    } else if (rtl) {
      right = previous?.borderLeft ?? right;
      if (!last) left = .none;
    } else {
      left = previous?.borderRight ?? left;
      if (!last) right = .none;
    }
    return ElBorder.only(
      borderTop: top,
      borderBottom: bottom,
      borderLeft: left,
      borderRight: right,
      align: border.align,
    );
  }
}
