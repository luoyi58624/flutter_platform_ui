import 'dart:math' show pi;

import 'package:flutter/animation.dart' show Curve, Curves;

import '../styles/style/style.dart' show Animation, Style, TransitionStyle;

/// 为视图样式添加按压反馈。
extension StyleTapExt on Style {
  /// 将按压透明度设为 [opacity]，默认立即淡化并用 200ms 恢复。
  ///
  /// 保留显式字段过渡，仅有 [TransitionStyle.all] 时追加淡化过渡。
  /// 滚动区内的触摸由事件引擎自动区分点击与起滑。
  /// [duration] 和 [curve] 仅控制松开后的恢复动画。
  Style withTapFade({
    double opacity = 0.2,
    Duration duration = const Duration(milliseconds: 200),
    Curve curve = Curves.easeInOutQuad,
  }) {
    const enter = TransitionStyle.field(.opacity, .zero);
    final leave = TransitionStyle.field(.opacity, duration, curve);

    List<TransitionStyle> withOpacityTransition(List<TransitionStyle>? transitions, TransitionStyle fallback) {
      if (transitions != null && transitions.any((item) => item.explicitlyCovers(.opacity))) {
        return transitions;
      }
      return [...?transitions, fallback];
    }

    final tapTransitions = onTap?.transition;
    return merge(
      Style(
        transition: withOpacityTransition(transition, leave),
        onTap: Style(
          opacity: opacity,
          // 按压表整体替换常态表，继承其他字段过渡以便与缩放等效果组合。
          transition: tapTransitions == null ? [...?transition, enter] : withOpacityTransition(tapTransitions, enter),
        ),
      ),
    );
  }

  /// 将按压态的变换设为 [scale] 倍缩放，保留其他按压属性及已有过渡。
  ///
  /// [duration] 和 [curve] 同时控制按下和恢复动画。
  /// 保留显式字段过渡，仅有 [TransitionStyle.all] 时追加缩放过渡。
  Style withTapScale({
    double scale = 0.95,
    Duration duration = const Duration(milliseconds: 100),
    Curve curve = Curves.easeOut,
  }) {
    List<TransitionStyle> withScaleTransition(List<TransitionStyle>? transitions) {
      if (transitions != null && transitions.any((item) => item.explicitlyCovers(.transform))) {
        return transitions;
      }
      return [...?transitions, .field(.transform, duration, curve)];
    }

    final tapTransitions = onTap?.transition;
    return merge(
      Style(
        transition: withScaleTransition(transition),
        onTap: Style(
          transform: .scale(scale),
          transition: tapTransitions == null ? null : withScaleTransition(tapTransitions),
        ),
      ),
    );
  }
}

/// 为视图样式添加循环旋转动画。
extension StyleLoadingExt on Style {
  // 共享只读关键帧，以引用区分本扩展的旋转与调用方自定义的动画。
  static final _frames = Map<int, Style>.unmodifiable({
    0: Style(transform: .rotate(0)),
    100: Style(transform: .rotate(2 * pi)),
  });

  /// 追加匀速旋转，重复调用只更新本扩展的动画，保留其他动画及其顺序。
  ///
  /// [duration] 为旋转一圈的时长，非正值不旋转。[enabled] 为 false 时暂停在当前角度。
  /// 旋转和按压缩放都使用 [Style.transform]，即使暂停也会占用该字段。
  /// 需要同时使用时，将缩放放在外层，旋转放在内层。
  Style withLoading({bool enabled = true, Duration duration = const Duration(seconds: 2)}) {
    final rotation = Animation(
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
