import 'package:flutter/foundation.dart' show immutable, setEquals;
import 'package:flutter/gestures.dart' show PointerDeviceKind;

/// 弹窗的长按识别与打开后的行为。仅在启用长按触发时生效。
@immutable
class ElLongPressIntent {
  const ElLongPressIntent({
    this.devices = const {.touch, .stylus},
    this.openDelay,
    this.cancelDistance,
    this.haptics = false,
    this.showDuration,
    this.startTimerOnRelease = false,
    this.keepOpenOnHover = true,
    this.keepOpenOnPress = true,
  }) : assert(cancelDistance == null || (cancelDistance >= 0 && cancelDistance < double.infinity));

  /// 允许长按的设备，按每次输入筛选。空集合禁用长按。
  final Set<PointerDeviceKind> devices;

  /// 从按下到识别长按的时间。留空沿用 ElEvent 全局设置，默认 500 毫秒。
  final Duration? openDelay;

  /// 识别前允许偏离按下位置的距离。留空沿用 ElEvent 的长按移动容差。
  final double? cancelDistance;

  /// 手指或触控笔长按成功打开时发送一次轻触感。
  final bool haptics;

  /// 本次长按打开后的显示时长。留空不自动关闭。
  final Duration? showDuration;

  /// 等触发长按的指针松开后再开始计时。配合 Duration.zero 可在松手时关闭。
  final bool startTimerOnRelease;

  /// 鼠标移入面板或启用了悬停的触发元素时，取消本次自动关闭。
  final bool keepOpenOnHover;

  /// 按下面板时取消本次自动关闭。
  final bool keepOpenOnPress;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElLongPressIntent &&
          setEquals(devices, other.devices) &&
          openDelay == other.openDelay &&
          cancelDistance == other.cancelDistance &&
          haptics == other.haptics &&
          showDuration == other.showDuration &&
          startTimerOnRelease == other.startTimerOnRelease &&
          keepOpenOnHover == other.keepOpenOnHover &&
          keepOpenOnPress == other.keepOpenOnPress;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(devices),
    openDelay,
    cancelDistance,
    haptics,
    showDuration,
    startTimerOnRelease,
    keepOpenOnHover,
    keepOpenOnPress,
  );
}
