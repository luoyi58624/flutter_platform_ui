import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show TransitionStyle;

/// 选区控件在自己的显示和退场路径上使用同一份根样式时序。
extension SelectionTransitionTiming on TransitionStyle {
  Duration get totalDuration =>
      (duration > Duration.zero ? duration : Duration.zero) + (delay > Duration.zero ? delay : Duration.zero);

  Curve get delayedCurve {
    if (delay <= Duration.zero) return curve;
    return Interval(delay.inMicroseconds / totalDuration.inMicroseconds, 1, curve: curve);
  }
}
