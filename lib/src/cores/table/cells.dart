part of 'index.dart';

// 表格内置的小控件：选择框、展开箭头与排序方向指示。外观全部来自 ElTableStyle。

/// 行内控件独占点击；排序表头仍允许点击冒泡，拖拽换序由表头单独提供。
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
  ElTableStyle style, {
  required Style hitStyle,
  required bool checked,
  required bool indeterminate,
  required bool disabled,
  required VoidCallback onPressed,
}) {
  final active = checked || indeterminate;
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
      child: indeterminate
          ? const Div(style: Style(width: 8, height: 2, bgColor: Color(0xffffffff)))
          : checked
          ? Div(
              style: Style(
                width: 4,
                height: 8,
                margin: const .only(bottom: 2),
                transform: .rotate(0.7853981633974483),
                border: const Border.only(
                  borderRight: BorderSide(borderWidth: 1.6, borderColor: Color(0xffffffff)),
                  borderBottom: BorderSide(borderWidth: 1.6, borderColor: Color(0xffffffff)),
                ),
              ),
            )
          : null,
    ),
  );
}

/// 展开列的箭头按钮。
Widget _tableExpandArrow(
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
      width: 7,
      height: 10,
      bgColor: style.color ?? const Color(0xff727984),
      clipPath: const _TableTriangleClipper(AxisDirection.right),
      transform: expanded ? Transform.rotate(math.pi / 2) : null,
      transition: const [Transition.field(TransitionField.transform, Duration(milliseconds: 160))],
    ),
  ),
);

/// 当前排序列的方向指示，点击排序由整个表头单元格承担。
Widget _tableSortIndicator(Style style, {required bool ascending}) => Div(
  style: style,
  child: Div(
    style: Style(
      width: 8,
      height: 5,
      bgColor: style.color ?? const Color(0xff909399),
      clipPath: _TableTriangleClipper(ascending ? AxisDirection.up : AxisDirection.down),
    ),
  ),
);

/// 实心三角裁剪，用于排序指示和展开箭头。
class _TableTriangleClipper extends CustomClipper<Path> {
  const _TableTriangleClipper(this.direction);

  final AxisDirection direction;

  @override
  Path getClip(Size size) {
    final path = Path();
    switch (direction) {
      case AxisDirection.up:
        path
          ..moveTo(size.width / 2, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height);
      case AxisDirection.down:
        path
          ..moveTo(0, 0)
          ..lineTo(size.width, 0)
          ..lineTo(size.width / 2, size.height);
      case AxisDirection.right:
        path
          ..moveTo(0, 0)
          ..lineTo(size.width, size.height / 2)
          ..lineTo(0, size.height);
      case AxisDirection.left:
        path
          ..moveTo(size.width, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height / 2);
    }
    return path..close();
  }

  @override
  bool shouldReclip(covariant _TableTriangleClipper oldClipper) => oldClipper.direction != direction;

  @override
  bool operator ==(Object other) => other is _TableTriangleClipper && other.direction == direction;

  @override
  int get hashCode => direction.hashCode;
}
