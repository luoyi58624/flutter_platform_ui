import 'dart:math' show pi;

import '../cores/div/index.dart' show ElAnimation, ElStyle, ElTransition;
import '../official_widgets.dart' show Curve, Curves;

/// 为视图样式添加按压反馈。
extension ElStyleTapExt on ElStyle {
  /// 将按压透明度设为 [opacity]，默认立即淡化并用 200ms 恢复。
  ///
  /// 保留显式字段过渡，仅有 [ElTransition.all] 时追加淡化过渡。
  /// 触摸反馈保持时间仍由事件配置决定。
  /// [duration] 和 [curve] 仅控制松开后的恢复动画。
  ElStyle withTapFade({
    double opacity = 0.2,
    Duration duration = const Duration(milliseconds: 200),
    Curve curve = Curves.easeInOutQuad,
  }) {
    const enter = ElTransition.field(.opacity, Duration.zero);
    final leave = ElTransition.field(.opacity, duration, curve);

    List<ElTransition> withOpacityTransition(
      List<ElTransition>? transitions,
      ElTransition fallback,
    ) {
      if (transitions != null &&
          transitions.any((item) => item.explicitlyCovers(.opacity))) {
        return transitions;
      }
      return [...?transitions, fallback];
    }

    final tapTransitions = onTap?.transition;
    return merge(
      ElStyle(
        transition: withOpacityTransition(transition, leave),
        onTap: ElStyle(
          opacity: opacity,
          // 按压表整体替换常态表，继承其他字段过渡以便与缩放等效果组合。
          transition: tapTransitions == null
              ? [...?transition, enter]
              : withOpacityTransition(tapTransitions, enter),
        ),
      ),
    );
  }

  /// 将按压态的变换设为 [scale] 倍缩放，保留其他按压属性及已有过渡。
  ///
  /// [duration] 和 [curve] 同时控制按下和恢复动画。
  /// 保留显式字段过渡，仅有 [ElTransition.all] 时追加缩放过渡。
  ElStyle withTapScale({
    double scale = 0.95,
    Duration duration = const Duration(milliseconds: 100),
    Curve curve = Curves.easeOut,
  }) {
    List<ElTransition> withScaleTransition(List<ElTransition>? transitions) {
      if (transitions != null &&
          transitions.any((item) => item.explicitlyCovers(.transform))) {
        return transitions;
      }
      return [...?transitions, ElTransition.field(.transform, duration, curve)];
    }

    final tapTransitions = onTap?.transition;
    return merge(
      ElStyle(
        transition: withScaleTransition(transition),
        onTap: ElStyle(
          transform: .scale(scale),
          transition: tapTransitions == null
              ? null
              : withScaleTransition(tapTransitions),
        ),
      ),
    );
  }
}

/// 为视图样式添加循环旋转动画。
extension ElStyleLoadingExt on ElStyle {
  // 共享只读关键帧，以引用区分本扩展的旋转与调用方自定义的动画。
  static final _frames = Map<int, ElStyle>.unmodifiable({
    0: ElStyle(transform: .rotate(0)),
    100: ElStyle(transform: .rotate(2 * pi)),
  });

  /// 追加匀速旋转，重复调用只更新本扩展的动画，保留其他动画及其顺序。
  ///
  /// [duration] 为旋转一圈的时长，非正值不旋转。[enabled] 为 false 时暂停在当前角度。
  /// 旋转和按压缩放都使用 [ElStyle.transform]，即使暂停也会占用该字段。
  /// 需要同时使用时，将缩放放在外层，旋转放在内层。
  ElStyle withLoading({
    bool enabled = true,
    Duration duration = const Duration(seconds: 2),
  }) {
    final rotation = ElAnimation(
      keyframes: _frames,
      animationDuration: duration,
      animationTimingFunction: Curves.linear,
      animationIterationCount: double.infinity,
      animationPlayState: !enabled,
    );
    final animations = [...?animation];
    final index = animations.indexWhere((item) => identical(item.keyframes, _frames));
    if (index < 0) {
      animations.add(rotation);
    } else {
      animations[index] = rotation;
    }
    return copyWith(animation: animations);
  }
}
