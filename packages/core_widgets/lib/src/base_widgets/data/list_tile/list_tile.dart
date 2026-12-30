part of 'index.dart';

/// 列表项默认至少高 40，选中时高亮。只有可点击的行才显示悬停和按下反馈。
///
/// 各槽位均支持 [Div.child] 接受的内容。需要独立样式时可直接传入带样式的 [Div]。
class const ListTile({
  super.key,

  /// 正文标题，占用前后缀之间的剩余宽度。
  required final Object title,

  /// 排在标题下方的补充内容。
  final Object? subtitle,

  /// 正文前的图标或控件。
  final Object? leading,

  /// 正文后的内容。即使整行可点击，也不会自动添加箭头。
  final Object? trailing,

  /// 整份替换组内或默认行外观，支持 [Style.onSelected]、[Style.onDisabled] 等状态样式。
  final Style? style,

  /// 装饰已配置好事件和语义的整行，例如给 [Div] 添加波纹。
  /// 装饰器应先转发原按下回调，若事件已被阻止则跳过反馈，避免和行内控件重复响应。
  final Widget Function(Div item)? itemBuilder,

  /// 前缀、正文、后缀之间的水平间距。默认沿用 [ListGroup.spacing]，独立使用时为 8。
  final double? spacing,

  /// 前缀槽宽度，设置后即使没有前缀也会占位。默认沿用 [ListGroup.leadingWidth]。
  final double? leadingWidth,

  /// 是否禁用整行及其内部控件。
  final bool disabled = false,

  /// 当前选中状态，由调用方维护。
  final bool selected = false,

  /// 点击、键盘或读屏激活整行时调用。行内按钮、开关等控件独立响应。
  final EventHandler<TapEventDetails>? onTap,
}) extends StatelessWidget {
  static const _defaultStyle = Style(
    minHeight: 40,
    padding: .symmetric(horizontal: 12, vertical: 8),
    borderRadius: .all(.circular(6)),
    onSelected: .new(bgColor: .new(0xffe8efff), color: .new(0xff2861dd)),
    onDisabled: .new(opacity: .45),
  );

  static final _interactiveStyle = _defaultStyle.copyWith(
    cursor: SystemMouseCursors.click,
    onHover: const Style(bgColor: .new(0xfff4f7fc)),
    onTap: const Style(bgColor: .new(0xffdae6ff)),
    onFocusVisible: const Style(outline: .new(outlineWidth: 2, outlineOffset: -2, outlineColor: .new(0xff2861dd))),
    onDisabled: const Style(opacity: .45, cursor: SystemMouseCursors.forbidden),
  );

  /// 品牌传入的组件本身就是槽位，不必再包空盒。带键的内容保留独立父级，允许不同槽位复用同名键。
  static Widget _slot(Object value) => value is Widget && value.key == null ? value : Div(child: value);

  @override
  Widget build(BuildContext context) {
    final group = ListGroup.maybeOf(context);
    final width = leadingWidth ?? group?.leadingWidth;
    final row = Row(
      spacing: spacing ?? group?.spacing ?? 8,
      children: [
        if (width != null)
          SizedBox(
            width: width,
            child: Center(heightFactor: 1, child: leading == null ? null : _slot(leading!)),
          )
        else if (leading != null)
          _slot(leading!),
        Expanded(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [_slot(title), if (subtitle != null) _slot(subtitle!)],
          ),
        ),
        if (trailing != null) _slot(trailing!),
      ],
    );
    final interactive = onTap != null;
    final tap = disabled ? null : onTap;
    final semantics = Semantics(
      container: true,
      button: interactive ? true : null,
      selected: selected ? true : null,
      enabled: interactive ? !disabled : null,
      onTap: tap == null
          ? null
          : () => tap(TapEventDetails(globalPosition: Offset.zero, localPosition: Offset.zero, tapCount: 1)),
    );
    final item = Div(
      style:
          style ??
          group?.itemStyle ??
          StyleContext(context).getStyle(Tokens.listTile) ??
          (interactive ? _interactiveStyle : _defaultStyle),
      selected: selected,
      disabled: disabled,
      semantics: semantics,
      event: tap == null
          ? null
          : Event(
              config: const EventConfig(keyboardActivation: .button),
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
