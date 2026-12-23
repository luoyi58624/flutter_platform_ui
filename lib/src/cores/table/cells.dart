part of 'index.dart';

// 表格内置的小控件：选择框、展开箭头与排序方向指示。外观全部来自 ElTableStyle。

/// 行内控件独占点击；排序表头仍允许点击冒泡，拖拽换序由表头单独提供。
ElEvent _tableCellEvent(VoidCallback activate, {bool stopRowTap = true}) {
  void tap(ElEventDetails event) {
    if (stopRowTap) event.stopPropagation();
    if (!event.defaultPrevented) activate();
  }

  return ElEvent(
    onTapDown: stopRowTap ? (event) => event.stopPropagation() : null,
    onTap: tap,
    onKeyDown: (event) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
        tap(event);
        event.preventDefault();
      } else if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.escape && event.keyboardTapMatched) {
        event.preventDefault();
      }
    },
    onKeyUp: (event) {
      if (event.logicalKey != LogicalKeyboardKey.space || !event.keyboardTapMatched) return;
      tap(event);
      event.preventDefault();
    },
  );
}

/// 行选择框与表头全选框。
Widget _tableCheckbox(
  ElTableStyle style, {
  required ElStyle hitStyle,
  required bool checked,
  required bool indeterminate,
  required bool disabled,
  required VoidCallback onPressed,
}) {
  final active = checked || indeterminate;
  return ElView(
    disabled: disabled,
    selected: active,
    style: hitStyle,
    event: disabled ? null : _tableCellEvent(onPressed),
    semantics: ElSemantics(
      container: true,
      mergeDescendants: true,
      button: true,
      enabled: !disabled,
      selected: active ? true : null,
      onTap: disabled ? null : onPressed,
    ),
    child: ElView(
      style: active ? style.selection.merge(style.selectionActive) : style.selection,
      child: indeterminate
          ? const ElView(style: ElStyle(width: 8, height: 2, bgColor: Color(0xffffffff)))
          : checked
          ? ElView(
              style: ElStyle(
                width: 4,
                height: 8,
                margin: const .only(bottom: 2),
                transform: .rotate(0.7853981633974483),
                border: const ElBorder.only(
                  borderRight: ElBorderSide(borderWidth: 1.6, borderColor: Color(0xffffffff)),
                  borderBottom: ElBorderSide(borderWidth: 1.6, borderColor: Color(0xffffffff)),
                ),
              ),
            )
          : null,
    ),
  );
}

/// 展开列的箭头按钮。
Widget _tableExpandArrow(
  ElStyle style, {
  required bool expanded,
  required bool disabled,
  required VoidCallback onPressed,
}) => ElView(
  disabled: disabled,
  selected: expanded,
  style: style,
  event: disabled ? null : _tableCellEvent(onPressed),
  semantics: ElSemantics(
    container: true,
    mergeDescendants: true,
    button: true,
    enabled: !disabled,
    selected: expanded ? true : null,
    onTap: disabled ? null : onPressed,
  ),
  child: ElView(
    style: ElStyle(
      width: 7,
      height: 10,
      bgColor: style.color ?? const Color(0xff727984),
      clipPath: const _TableTriangleClipper(AxisDirection.right),
      transform: expanded ? ElTransform.rotate(math.pi / 2) : null,
      transition: const [ElTransition.field(ElTransitionField.transform, Duration(milliseconds: 160))],
    ),
  ),
);

/// 当前排序列的方向指示，点击排序由整个表头单元格承担。
Widget _tableSortIndicator(ElStyle style, {required bool ascending}) => ElView(
  style: style,
  child: ElView(
    style: ElStyle(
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
