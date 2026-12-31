part of 'slider.dart';

/// [Tokens.slider]：单值、区间滑块共用的尺寸与吸附动效。
@immutable
class const SliderThemeData({
  /// 交互区样式。
  final Style? style,

  /// 组装轨道、填充、刻度和端点的样式，不参与数值与事件处理。
  final SliderBuilder? builder,

  /// 激活色。
  final Color? color,

  /// 圆形滑块用短边作为直径。
  final Size? thumbSize,

  /// 交互区的最小厚度。
  final double? height,

  /// 轨道厚度。
  final double? trackHeight,

  /// 定位和松手吸附的时间。
  final Duration? settleDuration,

  /// 吸附曲线。
  final Curve? settleCurve,
}) implements ElMergeModel<SliderThemeData> {
  this
    : assert(height == null || height >= 0 && height < double.infinity),
      assert(trackHeight == null || trackHeight >= 0 && trackHeight < double.infinity),
      assert(settleDuration == null || settleDuration >= Duration.zero);

  @override
  SliderThemeData merge(SliderThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          builder: other.builder ?? builder,
          color: other.color ?? color,
          thumbSize: other.thumbSize ?? thumbSize,
          height: other.height ?? height,
          trackHeight: other.trackHeight ?? trackHeight,
          settleDuration: other.settleDuration ?? settleDuration,
          settleCurve: other.settleCurve ?? settleCurve,
        );
}
