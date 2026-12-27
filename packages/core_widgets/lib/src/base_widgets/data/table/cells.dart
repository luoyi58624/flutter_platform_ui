part of 'table.dart';

/// 行内控件独占点击；排序表头仍允许点击冒泡，拖拽换序由表头单独提供。
Event _tableCellEvent(VoidCallback activate, {bool stopRowTap = true}) => Event(
  config: const EventConfig(keyboardActivation: .button),
  onTapDown: stopRowTap ? (event) => event.stopPropagation() : null,
  onTap: (event) {
    if (stopRowTap) event.stopPropagation();
    if (!event.defaultPrevented) activate();
  },
);

/// 图形取自实例，尺寸、颜色和交互状态由 TableStyle 控制。
extension on _TableViewState {
  /// 仅装饰现有热区，选择、展开、排序和事件冒泡仍由表格管理。
  Widget _control(TableControlType type, Div control) => widget.controlBuilder?.call(type, control) ?? control;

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
    final control = Div(
      disabled: disabled,
      selected: active,
      style: _checkboxHitStyle,
      event: disabled ? null : _tableCellEvent(onPressed),
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        properties: SemanticsProperties(
          label: label,
          enabled: !disabled,
          checked: checked,
          mixed: indeterminate,
          onTap: disabled ? null : onPressed,
        ),
      ),
      child: Div(
        style: active ? style.selection.merge(style.selectionActive) : style.selection,
        child: active ? (indeterminate ? icons?.remove ?? '−' : icons?.check ?? '✓') : null,
      ),
    );
    return _control(.checkbox, control);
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
    final control = Div(
      disabled: disabled,
      selected: expanded,
      style: style,
      event: disabled ? null : _tableCellEvent(onPressed),
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        label: label,
        button: true,
        enabled: !disabled,
        expanded: expanded,
        onTap: disabled ? null : onPressed,
      ),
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
    return _control(.expand, control);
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
