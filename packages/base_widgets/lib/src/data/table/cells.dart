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
  /// 行选择框与表头全选框。
  Widget _tableCheckbox(
    BuildContext context,
    TableStyle style, {
    required Style hitStyle,
    required bool checked,
    required bool indeterminate,
    required bool disabled,
    required VoidCallback onPressed,
  }) {
    final active = checked || indeterminate;
    final icons = active ? widget.icons : null;
    return Div(
      disabled: disabled,
      selected: active,
      style: hitStyle,
      event: disabled ? null : _tableCellEvent(onPressed),
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        button: true,
        enabled: !disabled,
        selected: active ? true : null,
        onTap: disabled ? null : onPressed,
      ),
      child: Div(
        style: active ? style.selection.merge(style.selectionActive) : style.selection,
        child: active ? (indeterminate ? icons?.remove ?? '−' : icons?.check ?? '✓') : null,
      ),
    );
  }

  /// 展开列的箭头按钮。
  Widget _tableExpandArrow(
    BuildContext context,
    Style style, {
    required bool expanded,
    required bool disabled,
    required VoidCallback onPressed,
  }) => Div(
    disabled: disabled,
    selected: expanded,
    style: style,
    event: disabled ? null : _tableCellEvent(onPressed),
    semantics: Semantics(
      container: true,
      mergeDescendants: true,
      button: true,
      enabled: !disabled,
      selected: expanded ? true : null,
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

  /// 当前排序列的方向指示，点击排序由整个表头单元格承担。
  Widget _tableSortIndicator(BuildContext context, Style style, {required bool ascending}) {
    final icons = widget.icons;
    return Div(
      style: style,
      child: Div(
        style: Style(
          iconSize: style.iconSize ?? 8,
          iconColor: style.iconColor ?? style.color ?? const Color(0xff909399),
        ),
        child: ascending ? icons?.ascending ?? '▲' : icons?.descending ?? '▼',
      ),
    );
  }
}
