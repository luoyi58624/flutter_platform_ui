import 'package:flutter/animation.dart' show Curve;

import '../../../../../../flutter_widgets.dart' show TickerModeData;
import '../../../../../styles/style/resolved.dart';
import '../../../../../styles/style/style.dart';
import '../../engin/engin.dart' show StyleSpec;
import '../../engin/bit_mask.dart';
import '../../engin/field_spec.dart';
import 'frame_clock.dart';

/// 字段轨道上的一个显式停靠点。
typedef _TrackStop = (double offset, Object? value);

/// 每条 [Animation] 声明的运行时时钟 + 预编译轨道。
class _KeyframeClock {
  _KeyframeClock(this.anim);

  /// 当前声明（timing 参数可被 [KeyframeRunner.sync] 原地更新，keyframes
  /// 变化则整个 clock 重建）。
  Animation anim;

  /// 累计已过时间（paused 期冻结）。
  Duration elapsed = Duration.zero;
  bool backwards = false;

  Duration get end => anim.animationDelay + anim.animationDuration * anim.animationIterationCount;

  /// 逐字段轨道：field → 按 offset 升序的显式停靠点表。keyframes 不变则终身复用。
  late final Map<TransitionField, List<_TrackStop>> tracks = _buildTracks(anim.keyframes);

  /// 非正时长没有播放阶段。无限循环没有末帧，有限动画也只有填充时才可能生效。
  bool get _inert =>
      anim.animationDuration <= Duration.zero &&
      (anim.animationIterationCount.isInfinite || anim.animationFillMode == AnimationFillMode.none);

  /// 有限动画即使没有播放阶段，也可能需要在延迟结束时切换填充样式。
  bool get needsTicking {
    if (anim.animationPlayState || _inert || tracks.isEmpty) return false;
    if (backwards) return elapsed > anim.animationDelay;
    if (anim.animationDuration <= Duration.zero) return elapsed < anim.animationDelay;
    if (anim.animationIterationCount.isInfinite) return true;
    return elapsed < end;
  }

  /// 本帧施加的方向进度；delay 与结束区间按 fill 决定，null 表示回落声明值。
  double? sampleProgress() {
    if (_inert) return null;
    final delay = anim.animationDelay;
    if (elapsed < delay) {
      return switch (anim.animationFillMode) {
        AnimationFillMode.backwards || AnimationFillMode.both => _mapDirection(0, 0),
        _ => null,
      };
    }
    final durationUs = anim.animationDuration.inMicroseconds;
    final count = anim.animationIterationCount;
    final tUs = (elapsed - delay).inMicroseconds;
    if (durationUs <= 0 || count == 0 || (count.isFinite && tUs >= durationUs * count)) {
      return switch (anim.animationFillMode) {
        AnimationFillMode.forwards || AnimationFillMode.both => _endProgress(),
        _ => null,
      };
    }
    var iter = tUs ~/ durationUs;
    // 有限次数下钳制到最后一次迭代。
    if (!count.isInfinite) {
      final maxIter = (count == count.floorToDouble()) ? count.toInt() - 1 : count.floor();
      if (iter > maxIter) iter = maxIter;
    }
    final p = (tUs - iter * durationUs) / durationUs;
    return _mapDirection(p, iter);
  }

  /// 播完后的末帧进度（最后一次迭代的终点，按 direction 映射；小数次数取
  /// 最后一段部分迭代的终点）。
  double _endProgress() {
    final count = anim.animationIterationCount;
    if (count == 0) return _mapDirection(0, 0);
    final lastIter = (count == count.floorToDouble()) ? count.toInt() - 1 : count.floor();
    final endP = (count - lastIter).clamp(0.0, 1.0);
    return _mapDirection(endP, lastIter);
  }

  double _mapDirection(double p, int iteration) {
    final reversed = switch (anim.animationDirection) {
      AnimationDirection.normal => false,
      AnimationDirection.reverse => true,
      AnimationDirection.alternate => iteration.isOdd,
      AnimationDirection.alternateReverse => iteration.isEven,
    };
    return reversed ? 1 - p : p;
  }

  static Map<TransitionField, List<_TrackStop>> _buildTracks(Map<int, Style> keyframes) {
    final percents = keyframes.keys.toList(growable: false)..sort();
    final tracks = <TransitionField, List<_TrackStop>>{};
    for (final percent in percents) {
      assert(percent >= 0 && percent <= 100, 'keyframe offset 百分比必须在 0..100：$percent');
      final frame = keyframes[percent]!;
      StyleVariants.validateVariant(frame);
      for (final (field, value) in StyleSpec.of(frame).declarations) {
        (tracks[field] ??= <_TrackStop>[]).add((percent / 100, value));
      }
    }
    return tracks;
  }
}

/// per-node 关键帧动画运行时（[RenderDiv] 持有，CSS animations 等价）。
class KeyframeRunner {
  /// 创建。[onTick] 在每帧推进后触发（宿主在回调里采样 + patch committed）。
  KeyframeRunner({required this.onTick, this.onActivity, this._tickerMode = TickerModeData.fallback});

  /// 每帧回调。
  final void Function() onTick;

  /// 与另一个动画通道共用宿主的时钟订阅，不需要运行时不监听环境。
  final void Function()? onActivity;
  bool get ticking => _clock?.active ?? false;

  final List<_KeyframeClock> _clocks = <_KeyframeClock>[];

  /// 上一次 [sample] 施加过的字段位图——本次未覆盖的差集字段需要回写 base
  /// （动画结束 / 声明移除的「摘除」语义）。
  FieldMask _lastAppliedMask = FieldMask.empty;

  AnimationClock? _clock;
  TickerModeData _tickerMode;
  bool _disposed = false;

  /// 同步宿主的 TickerMode，隐藏时保留关键帧相位而不请求新帧。
  set tickerMode(TickerModeData value) {
    _tickerMode = value;
    _clock?.tickerMode = value;
  }

  /// 已实际施加的字段不再由入场过渡覆盖。
  bool applies(TransitionField field) => FieldMask.has(_lastAppliedMask, field.index);

  /// 是否存在声明（含已播完但 fill 仍生效的）。
  bool get hasClocks => _clocks.isNotEmpty;

  /// 反走已采样的时间，不改变关键帧声明自身的 direction，也不倒等入场延迟。
  set backwards(bool value) {
    for (final clock in _clocks) {
      clock.backwards = value;
      // 一帧可能跨过终点，倒放只从实际末帧开始，不倒等多余时间。
      if (value && clock.anim.animationIterationCount.isFinite && clock.elapsed > clock.end) {
        clock.elapsed = clock.end;
      }
    }
    _syncTicking();
  }

  /// 对齐声明表（宿主每次 cascade 调用）。
  ///
  /// 匹配规则（对齐 CSS animation-name 语义，keyframes 表 ≈ name）：按列表
  /// index 对位，keyframes 相等 → 同一动画，timing 参数原地更新、时钟不重启；
  /// keyframes 变化 → 视为换了动画，从头播。表长缩短的尾部时钟丢弃（CSS 移除
  /// animation-name 即取消，字段回 base 由下次 [sample] 的差集回写完成）。
  void sync(List<Animation> animations) {
    assert(!_disposed, 'sync after dispose');
    for (var i = 0; i < animations.length; i++) {
      final decl = animations[i];
      if (i < _clocks.length) {
        final clock = _clocks[i];
        if (Animation.keyframesEqual(clock.anim.keyframes, decl.keyframes)) {
          clock.anim = decl;
          continue;
        }
        _clocks[i] = _KeyframeClock(decl);
      } else {
        _clocks.add(_KeyframeClock(decl));
      }
    }
    if (_clocks.length > animations.length) {
      _clocks.removeRange(animations.length, _clocks.length);
    }
    _syncTicking();
  }

  /// 以 [base]（不含动画覆盖的干净 target）为基值采样当前帧的字段覆盖表。
  ///
  /// 返回表包含：当前施加的动画字段值 + 上次施加但本次已摘除字段的 base 回写
  /// （调用方经 `CascadeTick.writeFieldsFromAnimation` diff-safe 落 committed）。

  Map<TransitionField, Object?> sample(ResolvedStyle base) {
    final values = <TransitionField, Object?>{};
    var appliedMask = FieldMask.empty;
    for (final clock in _clocks) {
      final progress = clock.sampleProgress();
      if (progress == null) continue;
      for (final entry in clock.tracks.entries) {
        final field = entry.key;
        values[field] = _sampleTrack(
          field: field,
          stops: entry.value,
          progress: progress,
          curve: clock.anim.animationTimingFunction,
          base: base,
        );
        appliedMask = FieldMask.setBit(appliedMask, field.index);
      }
    }
    // 摘除差集：上次施加、本次没施加 → 回写 base 值（动画结束 fill none /
    // 声明被移除，字段回落 cascade 基值）。
    var removed = FieldMask.andNot(_lastAppliedMask, appliedMask);
    while (removed.isNotEmpty) {
      final idx = FieldMask.lowestIndex(removed);
      removed = FieldMask.clearBit(removed, idx);
      final field = TransitionField.values[idx];
      values[field] = field.read(base);
    }
    _lastAppliedMask = appliedMask;
    return values;
  }

  /// 单字段轨道采样：定位 [progress] 所在段，段内 curve 缓动后 lerp。
  Object? _sampleTrack({
    required TransitionField field,
    required List<_TrackStop> stops,
    required double progress,
    required Curve curve,
    required ResolvedStyle base,
  }) {
    // 隐式端点（CSS implicit keyframe）：progress 落在首停靠点前 / 末停靠点后
    // 时，缺失侧以 base 值补位。
    var index = 0;
    while (index < stops.length && stops[index].$1 <= progress) {
      index++;
    }
    final from = index == 0 ? null : stops[index - 1];
    final to = index == stops.length ? null : stops[index];
    final fromOffset = from?.$1 ?? 0.0;
    final toOffset = to?.$1 ?? 1.0;
    final fromValue = from == null ? field.read(base) : from.$2;
    if (fromOffset >= toOffset) return fromValue;
    final localT = ((progress - fromOffset) / (toOffset - fromOffset)).clamp(0.0, 1.0);
    return field.lerp(fromValue, to == null ? field.read(base) : to.$2, curve.transform(localT));
  }

  /// detach 语义：时钟清零 + 停表（CSS 元素移出文档；重挂载后 [sync] 重建
  /// 时钟从头播）。[_lastAppliedMask] 一并清零——committed 会随重挂载重建。
  void reset() {
    _clocks.clear();
    _lastAppliedMask = FieldMask.empty;
    _clock?.stop();
  }

  /// 释放资源。
  void dispose() {
    _disposed = true;
    _clock?.dispose();
    _clock = null;
    _clocks.clear();
  }

  void _syncTicking() {
    if (_clocks.any((clock) => clock.needsTicking)) {
      (_clock ??= AnimationClock(_tick, onActivity: onActivity, tickerMode: _tickerMode)).start();
    } else {
      _clock?.stop();
    }
  }

  void _tick(Duration dt) {
    for (final clock in _clocks) {
      if (!clock.needsTicking) continue;
      if (clock.backwards) {
        clock.elapsed -= dt;
        if (clock.elapsed < clock.anim.animationDelay) clock.elapsed = clock.anim.animationDelay;
      } else {
        clock.elapsed += dt;
      }
    }
    onTick();
    // 推进后可能全部播完 / 暂停：最后这次 onTick 已把 fill 终态（或摘除回写）
    // 采样出去，停表即可。
    _syncTicking();
  }
}
