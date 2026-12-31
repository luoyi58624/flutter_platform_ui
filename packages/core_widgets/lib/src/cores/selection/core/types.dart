part of 'core.dart';

enum LongPressSelection { word, paragraph }

typedef SelectionMagnifierFocus = ({double caretX, SelectionLineGeometry line});

enum SelectionHandleSide { start, end }

enum SelectionDragKind { longPress, caret, handle }

/// 交互与几何用值快照。换边只改变会话里的物理句柄映射。
typedef SelectionDragInfo = ({SelectionDragKind kind, SelectionHandleSide? side, Offset globalPosition});
typedef SelectionHandleEndpoint = ({
  SelectionHandleSide side,
  Offset globalPosition,
  double lineHeight,
  bool visible,
  TextDirection textDirection,
  Color? handleColor,
});

extension SelectionHandleGeometry on SelectionHandleEndpoint {
  Offset get globalBottom => globalPosition.translate(0, lineHeight);
}

/// 双端离屏时停靠 dockViewport，编辑器可单独指定可见内容的工具条锚点。
typedef SelectionEndpointsInfo = ({
  SelectionHandleEndpoint start,
  SelectionHandleEndpoint end,
  bool isCollapsed,
  Rect? dockViewport,
  Rect? toolbarAnchor,
  Rect? fieldBounds,
});
