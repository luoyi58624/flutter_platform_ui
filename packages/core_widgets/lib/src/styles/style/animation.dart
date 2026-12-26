part of 'style.dart';

/// CSS `animation-direction`。
enum AnimationDirection {
  /// 每次迭代都从 0% 播到 100%。
  normal,

  /// 每次迭代都从 100% 播到 0%。
  reverse,

  /// 奇偶迭代交替正反（第 0 次正向）。
  alternate,

  /// 奇偶迭代交替反正（第 0 次反向）。
  alternateReverse,
}

/// CSS `animation-fill-mode`。
enum AnimationFillMode {
  /// delay 期与结束后都不施加关键帧样式（回落 base）。
  none,

  /// 结束后停在最后一帧（按 direction / iterationCount 映射的终点进度）。
  forwards,

  /// delay 期提前施加第一帧（按 direction 映射的起点进度）。
  backwards,

  /// [forwards] + [backwards]。
  both,
}

/// 关键帧动画声明。`Style.animation` 的元素类型 —— CSS `animation` 简写 +
/// `@keyframes` 的合体（无命名层，keyframes 直接内联）。
@immutable
class Animation {
  /// 创建关键帧动画声明。
  const Animation({
    required this.keyframes,
    required this.animationDuration,
    this.animationTimingFunction = Curves.ease,
    this.animationDelay = Duration.zero,
    this.animationIterationCount = 1,
    this.animationDirection = AnimationDirection.normal,
    this.animationFillMode = AnimationFillMode.none,
    this.animationPlayState = false,
  }) : assert(animationIterationCount >= 0, 'animationIterationCount 不能为负');

  /// 关键帧表：offset 百分比整数（0..100）→ 样式帧。表本身即 CSS `@keyframes` 块。
  ///
  /// 帧的**身份锚**：rebuild 时 runner 按「keyframes 相等」判定是否同一动画
  /// （等价 CSS 的 animation-name 不变）——仅改 timing 参数（animationDuration / animationPlayState
  /// 等）原地更新不重启；keyframes 变了才视为新动画从头播。
  final Map<int, Style> keyframes;

  /// 单次迭代时长（CSS `animation-duration`）。
  /// 非正值时不循环：有限动画在延迟后直接进入结束态，仍遵循填充模式；
  /// 无限动画不施加关键帧样式，也不请求动画帧。
  final Duration animationDuration;

  /// 逐段缓动（CSS `animation-timing-function`，默认 ease）。
  final Curve animationTimingFunction;

  /// 起播延迟（CSS `animation-delay`）。
  final Duration animationDelay;

  /// 迭代次数（CSS `animation-iteration-count`）：可为小数；`double.infinity`
  /// = 无限循环。默认 1。
  final double animationIterationCount;

  /// 播放方向（CSS `animation-direction`）。
  final AnimationDirection animationDirection;

  /// 填充模式（CSS `animation-fill-mode`）。
  final AnimationFillMode animationFillMode;

  /// 播放状态（CSS `animation-play-state`）：true 为 paused，false 为 running。
  final bool animationPlayState;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Animation) return false;
    return animationDuration == other.animationDuration &&
        animationTimingFunction == other.animationTimingFunction &&
        animationDelay == other.animationDelay &&
        animationIterationCount == other.animationIterationCount &&
        animationDirection == other.animationDirection &&
        animationFillMode == other.animationFillMode &&
        animationPlayState == other.animationPlayState &&
        keyframesEqual(keyframes, other.keyframes);
  }

  @override
  int get hashCode => Object.hash(
    animationDuration,
    animationTimingFunction,
    animationDelay,
    animationIterationCount,
    animationDirection,
    animationFillMode,
    animationPlayState,
    Object.hashAllUnordered(keyframes.keys),
  );

  /// keyframes 表逐项相等（offset 集合 + 每帧 Style ==）。
  ///
  /// runner 用它做「同一动画」判定（保时钟不重启），公开是因为白盒测试与
  /// runner 不在同一 library。
  static bool keyframesEqual(Map<int, Style> a, Map<int, Style> b) => mapEquals(a, b);
}
