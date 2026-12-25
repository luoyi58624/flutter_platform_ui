import '../../../../flutter_widgets.dart';

/// 放大镜的尺寸和绘制方式。同一份样式可由独立放大镜和选区复用。
@immutable
abstract class MagnifierStyle {
  /// 供自定义镜框继承。
  const MagnifierStyle();

  /// 镜框尺寸。选区在绘制前用它计算镜框位置、屏幕边界及句柄遮挡。
  Size get size;

  /// 在 [size] 范围内绘制镜框。采样偏移以镜框中心为原点，透明度范围为 0 到 1。
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity});
}
