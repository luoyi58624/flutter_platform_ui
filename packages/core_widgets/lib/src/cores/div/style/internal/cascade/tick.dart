import 'dart:ui' show Size;

import 'package:flutter/animation.dart' show Curve;

import '../../../../../styles/style/resolved.dart';
import '../../../../../styles/style/style.dart';
import '../animation/driver.dart';
import '../animation/field_animation.dart';
import '../../engin/bit_mask.dart';
import '../../engin/builder.dart';
import '../../engin/field_spec.dart';

/// cascade tick 一帧的输出。
typedef CascadeTickResult = ({
  /// 本帧实际生效的 committed。
  ///
  /// - 未启动动画的字段：取 newTarget 值
  /// - 已启动动画的字段：保持 oldCommitted 值（driver 在 onTick 时单独更新）
  ResolvedStyle newCommitted,

  /// 本帧相对 oldCommitted 改变的字段（不含正在动画的字段）。
  FieldMask changedMask,
});

/// 比较已解析的快照并同步字段动画。不负责解析声明或查找父级。
class CascadeTick {
  const CascadeTick._();

  /// 仅对已有时间输入的节点同步动画。声明只用于取得有效时序，不再计算目标。
  /// [reverse] 仅在换向时指定：true 退回起点，false 恢复前进，null 表示普通改值。
  static CascadeTickResult tick({
    required ResolvedStyle newTarget,
    required ResolvedStyle oldCommitted,
    required Style? style,
    required int state,
    required StyleAnimationDriver? driver,
    bool? reverse,
    StyleAnimationDriver Function()? createDriver,
    Size? previousBox,
    Duration? forceTransitionDuration,
    Curve? forceTransitionCurve,
    FieldMask inheritedThemeAnimationMask = FieldMask.empty,
    FieldMask keyframeAnimationMask = FieldMask.empty,
  }) {
    final iterMask = FieldSpecs.changedGroups(oldCommitted, newTarget);
    var changedMask = FieldMask.empty;
    ResolvedStyleBuilder? builder;

    // activeFields 是稳定快照。跳过的组已到达目标，不应继续旧动画。
    if (driver != null && driver.hasActiveAnimations) {
      for (final field in driver.activeFields) {
        if (!FieldMask.has(iterMask, field.index)) driver.cancelAnimation(field);
      }
    }

    final hasForce = forceTransitionDuration != null && forceTransitionCurve != null;
    final transitions = hasForce ? const <TransitionStyle>[] : _effectiveTransitions(style: style, state: state);

    for (final field in iterMask.fields) {
      final currentVal = field.read(oldCommitted);
      final targetVal = field.read(newTarget);

      if (_valuesEqual(currentVal, targetVal)) {
        driver?.cancelAnimation(field);
        continue;
      }

      // 关键帧和父级主题都已给出本帧的值。摘除关键帧的恢复值也不能再套一轮过渡。
      if (FieldMask.has(keyframeAnimationMask, field.index) ||
          FieldMask.has(inheritedThemeAnimationMask, field.index)) {
        driver?.cancelAnimation(field);
        changedMask = FieldMask.setBit(changedMask, field.index);
        continue;
      }
      final runningAnim = driver?.animationOf(field);
      if (runningAnim != null && _valuesEqual(runningAnim.to, targetVal)) {
        field.write(builder ??= ResolvedStyleBuilder.fromExisting(newTarget), currentVal);
        continue;
      }

      final transition = _coveringTransition(transitions, field);
      // 主题切换覆盖局部过渡。零时长的主题必须在变量更新当帧提交颜色。
      final shouldAnimate = hasForce
          ? forceTransitionDuration > Duration.zero
          : transition != null && (transition.duration != Duration.zero || transition.delay != Duration.zero);

      // 不能在仅声明时序、没有可播放差异时创建驱动。
      final active = shouldAnimate && !field.isDiscrete ? (driver ??= createDriver?.call()) : null;
      if (active != null) {
        final duration = hasForce ? forceTransitionDuration : transition!.duration;
        final curve = hasForce ? forceTransitionCurve : transition!.curve;
        // 只有 Transition 主动换向才复用原轨道。普通样式改值仍从当前帧插值。
        final turn =
            reverse != null &&
            !hasForce &&
            runningAnim != null &&
            runningAnim.duration == duration &&
            _valuesEqual(runningAnim.from, targetVal);
        // 启动动画 → committed 通常保持旧声明；仅 auto 长度必须钉在快照后的
        // t=0 值，避免 builder 已带入其他新样式时重新按 auto 布局而跳帧。
        final animation = FieldAnimation(
          field: field,
          from: turn ? runningAnim.to : currentVal,
          to: targetVal,
          duration: duration,
          curve: reverse == true && !hasForce ? curve.flipped : curve,
          delay: hasForce || reverse == true ? .zero : transition!.delay,
          isThemeMode: hasForce,
        );
        if (turn) animation.reverseFrom(runningAnim);
        // 离开 auto 时冻结上次真实布局值，不让新内容改变起点。首挂还没有布局时等本帧回报。
        final freeze = currentVal == null && previousBox != null && animation.needsLengthSnapshot;
        if (freeze) {
          animation.replaceNullLerpEndpoint(.pixels(field == .width ? previousBox.width : previousBox.height));
        }
        active.startAnimation(animation);
        field.write(
          builder ??= ResolvedStyleBuilder.fromExisting(newTarget),
          freeze ? animation.currentValue() : currentVal,
        );
      } else {
        // 立即写新值
        driver?.cancelAnimation(field);
        changedMask = FieldMask.setBit(changedMask, field.index);
      }
    }

    return (newCommitted: builder == null ? newTarget : builder.build(), changedMask: changedMask);
  }

  /// 动画 tick 时批量更新所有字段 — 单次 builder + 单次 build。
  ///
  /// N 个活跃动画只需 1 个 ResolvedBox 拷贝（vs 旧逐字段 N 次拷贝）。返回的
  /// [changedMask] 不含未实际变化的字段（diff-safe）。全部等值时不分配
  /// builder（lazy alloc）。
  static (ResolvedStyle, FieldMask) writeFieldsFromAnimation({
    required ResolvedStyle oldCommitted,
    required Map<TransitionField, Object?> fieldValues,
  }) {
    ResolvedStyleBuilder? builder;
    var changed = FieldMask.empty;
    for (final MapEntry(key: field, :value) in fieldValues.entries) {
      if (_valuesEqual(field.read(oldCommitted), value)) continue;
      field.write(builder ??= ResolvedStyleBuilder.fromExisting(oldCommitted), value);
      changed = .setBit(changed, field.index);
    }
    if (builder == null) return (oldCommitted, changed);
    return (builder.build(), changed);
  }

  static bool _valuesEqual(Object? a, Object? b) => identical(a, b) || a == b;

  /// 按 cascade 优先级算 effective transitions。
  static List<TransitionStyle> _effectiveTransitions({required Style? style, required int state}) =>
      _effectiveVariantList(style: style, state: state, read: _readTransitions) ?? const <TransitionStyle>[];

  /// 按 cascade 优先级算 effective animations（CSS `animation-*` longhand
  /// 覆盖语义，取值链与 [_effectiveTransitions] 完全同构：变体声明的表整表
  /// 替换 base 表）。keyframe runner 每次 cascade 用它对齐声明。
  static List<Animation> effectiveAnimations({required Style? style, required int state}) =>
      _effectiveVariantList(style: style, state: state, read: _readAnimations) ?? const <Animation>[];

  static List<TransitionStyle>? _readTransitions(Style s) => s.transition;
  static List<Animation>? _readAnimations(Style s) => s.animation;

  /// longhand 列表字段（transition / animation）的统一变体覆盖链。
  static List<T>? _effectiveVariantList<T>({
    required Style? style,
    required int state,
    required List<T>? Function(Style) read,
  }) {
    if (style == null) return null;

    var result = read(style);
    for (final variant in StyleVariants.activeVariantsOf(style, state)) {
      result = read(variant) ?? result;
    }
    return result;
  }

  /// 找到覆盖某字段的**effective** transition（含变体 longhand 覆盖语义）。
  static TransitionStyle? firstCoveringTransition({
    required Style? style,
    required int state,
    required TransitionField field,
  }) => _coveringTransition(_effectiveTransitions(style: style, state: state), field);

  /// 后声明的过渡优先，包括显式声明的零时长过渡。
  static TransitionStyle? _coveringTransition(List<TransitionStyle> transitions, TransitionField field) {
    for (var i = transitions.length - 1; i >= 0; i--) {
      if (transitions[i].covers(field)) return transitions[i];
    }
    return null;
  }
}
