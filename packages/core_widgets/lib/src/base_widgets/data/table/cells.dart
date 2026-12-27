part of 'table.dart';

/// 图形取自实例，尺寸、颜色和交互状态由 TableStyle 控制。
extension on _TableViewState {
  /// 保留表格的 Enter / 空格策略并截断行点击，切换和半选语义交给 Checkbox。
  static final _selectionEvent = Event(
    config: const EventConfig(keyboardActivation: .button),
    onTapDown: (event) => event.stopPropagation(),
    onTap: (event) => event.stopPropagation(),
  );

  /// 排序表头允许点击冒泡，行内按钮独占点击。
  Event _tableCellEvent(VoidCallback activate, {bool stopRowTap = true}) => Event(
    config: const EventConfig(keyboardActivation: .button),
    onTapDown: stopRowTap ? (event) => event.stopPropagation() : null,
    onTap: (event) {
      if (stopRowTap) event.stopPropagation();
      if (!event.defaultPrevented) activate();
    },
  );

  /// 行选择框与表头全选框。
  Widget _tableCheckbox(
    TableStyle style, {
    required String? label,
    required bool checked,
    required bool indeterminate,
    required bool disabled,
    required VoidCallback onPressed,
  }) {
    final active = checked || indeterminate;
    final icons = active ? widget.icons : null;
    final checkbox = Checkbox(
      grouped: true,
      value: checked,
      indeterminate: indeterminate,
      disabled: disabled,
      semanticLabel: label,
      event: _selectionEvent,
      onChanged: disabled ? null : (_) => onPressed(),
      style: _checkboxHitStyle,
      builder: (_, _) => Div(
        style: active ? style.selection.merge(style.selectionActive) : style.selection,
        child: active ? (indeterminate ? icons?.remove ?? '−' : icons?.check ?? '✓') : null,
      ),
    );
    return widget.checkboxBuilder?.call(checkbox) ?? checkbox;
  }

  /// 展开列的箭头按钮。
  Widget _tableExpandArrow(
    BuildContext context,
    Style style, {
    required String? label,
    required bool expanded,
    required bool disabled,
    required VoidCallback onPressed,
  }) {
    final button = Button(
      disabled: disabled,
      expanded: expanded,
      semanticLabel: label,
      style: style,
      event: disabled ? null : _tableCellEvent(onPressed),
      child: Div(
        style: Style(
          iconSize: style.iconSize ?? 10,
          iconColor: style.iconColor ?? style.color ?? const Color(0xff727984),
          transform: expanded
              ? Transform.rotate(Directionality.maybeOf(context) == .rtl ? -math.pi / 2 : math.pi / 2)
              : null,
          transition: const [Transition.field(TransitionField.transform, Duration(milliseconds: 160))],
        ),
        child: widget.icons?.expand ?? '›',
      ),
    );
    return widget.expandButtonBuilder?.call(button) ?? button;
  }

  /// 标题和箭头组成一个整体。数值列从尾部对齐时将箭头移到标题前面，避免遮住数字。
  Object _sortableContent(TableStyle style, Object content, TextAlign? align, bool? ascending) {
    final mark = switch (ascending) {
      true => widget.icons?.ascending ?? '▲',
      false => widget.icons?.descending ?? '▼',
      null => widget.unsortedIcon,
    };
    if (mark == null) return content;
    final title = content is Widget ? content : Div(child: content);
    final icon = ascending == null ? style.sort : style.sort.merge(style.sortActive);
    final width = icon.width is num ? (icon.width as num).toDouble() : 20.0;
    final indicator = ExcludeSemantics(
      child: Div(
        style: icon.copyWith(iconSize: icon.iconSize ?? 8, iconColor: icon.iconColor ?? icon.color),
        child: mark,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // 拖窄时优先保留标题，不能让箭头挤出列边界。
        if (constraints.maxWidth < width + 12) return title;
        final direction = Directionality.of(context);
        final trailing = _TableViewState._alignmentOf(align).resolve(direction).x > 0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: trailing ? TextDirection.rtl : TextDirection.ltr,
          spacing: 4,
          children: [
            Flexible(child: title),
            indicator,
          ],
        );
      },
    );
  }
}
