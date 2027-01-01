part of 'index.dart';

/// 列表项只接管本行的点击、键盘和读屏动作，子控件独立响应。
class ListTileState extends State<ListTile> {
  /// 合并祖先、分组和单行声明。分组仅作用于当前行。
  @protected
  Style? get style {
    final group = ListGroup.maybeOf(context);
    return StyleContext(context).getStyle(Tokens.listTile, group?.itemStyle)?.merge(widget.style) ?? widget.style;
  }

  @override
  Widget build(BuildContext context) => buildListTile(
    trailing: widget.trailing,
    style:
        widget.style ??
        ListGroup.maybeOf(context)?.itemStyle ??
        style ??
        (widget.onTap == null ? _defaultStyle : _interactiveStyle),
  );

  /// 品牌传入的组件本身就是槽位，不必再包空盒。带键的内容保留独立父级，允许不同槽位复用同名键。
  static Widget _slot(Object value) => value is Widget && value.key == null ? value : Div(child: value);

  /// 整行交互与布局共用一个节点。平台只装饰槽位和外观，按下反馈应尊重行内控件的拦截。
  @protected
  Widget buildListTile({
    required Style style,
    double spacing = _defaultSpacing,
    Object? leading,
    Object? title,
    Object? subtitle,
    Object? trailing,
    Widget Function(Div)? itemBuilder,
  }) {
    final group = ListGroup.maybeOf(context);
    final width = widget.leadingWidth ?? group?.leadingWidth;
    leading ??= widget.leading;
    subtitle ??= widget.subtitle;
    final row = Row(
      spacing: widget.spacing ?? group?.spacing ?? spacing,
      children: [
        if (width != null)
          SizedBox(
            width: width,
            child: Center(heightFactor: 1, child: leading == null ? null : _slot(leading)),
          )
        else if (leading != null)
          _slot(leading),
        Expanded(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [_slot(title ?? widget.title), if (subtitle != null) _slot(subtitle)],
          ),
        ),
        if (trailing != null) _slot(trailing),
      ],
    );
    final interactive = widget.onTap != null;
    final disabled = widget.disabled;
    final selected = widget.selected;
    final tap = disabled ? null : widget.onTap;
    final semantics = Semantics(
      container: true,
      button: interactive ? true : null,
      selected: selected ? true : null,
      enabled: interactive ? !disabled : null,
      onTap: tap == null ? null : () => tap(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1)),
    );
    final item = Div(
      style: style,
      selected: selected,
      disabled: disabled,
      semantics: semantics,
      event: tap == null
          ? null
          : .new(
              config: const .new(keyboardActivation: .button),
              onTapDown: itemBuilder == null
                  ? null
                  : (event) {
                      if (_hitsControl(context, event, semantics)) event.preventDefault();
                    },
              onTap: (event) {
                if (!event.defaultPrevented && !_hitsControl(context, event, semantics)) tap(event);
              },
            ),
      child: group == null ? row : _ListScope(child: row),
    );
    final result = itemBuilder?.call(item) ?? item;
    return interactive && TouchActionScope.contains(context) ? TouchAction(enabled: !disabled, child: result) : result;
  }

  /// 向外冒泡的点击不能再次激活整行。键盘看主焦点，指针只检查行内命中的控件。
  static bool _hitsControl(BuildContext context, TapEventDetails event, Semantics row) {
    if (event.keyEvent != null) return !event.hasPrimaryFocus;
    final root = context.findRenderObject();
    if (event.pointerEvent == null || root is! RenderBox || !root.hasSize) return false;
    final hits = BoxHitTestResult();
    root.hitTest(hits, position: root.globalToLocal(event.globalPosition));
    for (final hit in hits.path) {
      final target = hit.target;
      final props =
          (target is RenderDiv ? target.semantics?.properties : null) ??
          (target is RenderSemanticsAnnotations ? target.properties : null);
      // 外部装饰或滑选可能在行外再包一层，命中路径到本行的语义节点为止。
      if (identical(props, row.properties)) break;
      if (props != null &&
          (props.button == true ||
              props.link == true ||
              props.checked != null ||
              props.toggled != null ||
              props.textField == true)) {
        return true;
      }
    }
    return false;
  }
}
