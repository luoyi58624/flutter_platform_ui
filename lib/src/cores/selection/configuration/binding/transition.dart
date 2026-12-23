import 'package:flutter/widgets.dart';

import '../../../div/style/style.dart' show ElTransition;

/// 选区控件在自己的显示和退场路径上使用同一份根样式时序。
extension SelectionTransitionTiming on ElTransition {
  Duration get totalDuration =>
      (duration > Duration.zero ? duration : Duration.zero) + (delay > Duration.zero ? delay : Duration.zero);

  Curve get delayedCurve {
    if (delay <= Duration.zero) return curve;
    return Interval(delay.inMicroseconds / totalDuration.inMicroseconds, 1, curve: curve);
  }

  void animateVisibility(AnimationController controller, {required bool visible}) {
    if (visible) {
      controller.animateTo(1, duration: totalDuration, curve: delayedCurve);
    } else {
      controller.animateBack(0, duration: totalDuration, curve: delayedCurve);
    }
  }
}
