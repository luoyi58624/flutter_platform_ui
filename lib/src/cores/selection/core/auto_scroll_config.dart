import '../../../official_widgets.dart';

/// 边缘滚动曲线。每帧位移以 60 Hz 为基准，横向可指定独立的感应带。
@immutable
class const ElSelectionAutoScrollConfig({
  /// 距离视口边缘多少逻辑像素时开始滚动，设为零则只响应越界。
  required final double beltExtent,

  /// 横向感应带，默认沿用纵向距离。
  final double? horizontalBeltExtent,

  /// 从起步到满速需要越过的距离。
  required final double speedRampExtent,

  /// 每帧最大位移。
  required final double maxFrameDelta,

  /// 每帧起步位移。
  final double minFrameDelta = 0,
}) {
  /// 文档与编辑器的默认横向感应带宽度，单位为逻辑像素。
  static const double defaultHorizontalBeltExtent = 40.0;

  /// 触摸默认：纵向内侧 100、横向内侧 40 逻辑像素起滚，60Hz 下每帧 4 至 132 像素。
  static const ElSelectionAutoScrollConfig touch = ElSelectionAutoScrollConfig(
    beltExtent: 100.0,
    horizontalBeltExtent: defaultHorizontalBeltExtent,
    speedRampExtent: 150.0,
    maxFrameDelta: 132.0,
    minFrameDelta: 4.0,
  );

  /// 对象框选鼠标默认：内侧 20 逻辑像素起滚，60Hz 下每帧 5 至 1000 像素。
  static const ElSelectionAutoScrollConfig mouse = ElSelectionAutoScrollConfig(
    beltExtent: 20.0,
    speedRampExtent: 100.0,
    maxFrameDelta: 1000.0,
    minFrameDelta: 5.0,
  );

  /// 文档鼠标默认：纵向内侧 20、横向内侧 40 逻辑像素起滚。
  static final documentMouse = mouse.withBeltExtents(horizontal: defaultHorizontalBeltExtent);

  /// 读取指定轴向的感应带宽度。
  double beltExtentFor(Axis axis) => axis == Axis.horizontal ? horizontalBeltExtent ?? beltExtent : beltExtent;

  /// 单独覆盖两轴感应带，保留当前的速度曲线与未指定的轴。
  ElSelectionAutoScrollConfig withBeltExtents({double? vertical, double? horizontal}) {
    if (vertical == null && horizontal == null) return this;
    return ElSelectionAutoScrollConfig(
      beltExtent: vertical ?? beltExtent,
      horizontalBeltExtent: horizontal ?? beltExtentFor(Axis.horizontal),
      speedRampExtent: speedRampExtent,
      maxFrameDelta: maxFrameDelta,
      minFrameDelta: minFrameDelta,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ElSelectionAutoScrollConfig &&
        other.beltExtent == beltExtent &&
        other.beltExtentFor(Axis.horizontal) == beltExtentFor(Axis.horizontal) &&
        other.speedRampExtent == speedRampExtent &&
        other.maxFrameDelta == maxFrameDelta &&
        other.minFrameDelta == minFrameDelta;
  }

  @override
  int get hashCode =>
      Object.hash(beltExtent, beltExtentFor(Axis.horizontal), speedRampExtent, maxFrameDelta, minFrameDelta);
}
