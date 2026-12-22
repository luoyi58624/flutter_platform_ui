part of '../index.dart';

// 默认句柄只提供绘制、锚点和热区，交互继续由 binding 承载。
ElSelectionHandle _buildDefaultHandle(
  BuildContext context,
  TextSelectionHandleType type,
  double lineHeight,
  Color color,
) {
  // 光标水滴两端共用，选区端点的形状与锚点由当前平台决定。
  if (type == TextSelectionHandleType.collapsed) {
    return ElSelectionBehavior.createHandle(
      child: _WaterdropHandle(key: _handleVisualKey, color: color),
      size: _waterdropSize,
      anchor: Offset(_waterdropSize.width / 2, 0),
    );
  }
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      final size = Size(12, lineHeight + 10.5);
      return ElSelectionBehavior.createHandle(
        child: _IosSelectionHandle(key: _handleVisualKey, color: color, type: type, size: size, lineHeight: lineHeight),
        size: size,
        anchor: type == TextSelectionHandleType.left
            ? Offset(size.width / 2, size.height)
            : Offset(size.width / 2, lineHeight),
      );
    default:
      const size = Size.square(22);
      return ElSelectionBehavior.createHandle(
        child: _AndroidSelectionHandle(key: _handleVisualKey, color: color, type: type, size: size),
        size: size,
        anchor: type == TextSelectionHandleType.left ? Offset(size.width, 0) : Offset.zero,
      );
  }
}
